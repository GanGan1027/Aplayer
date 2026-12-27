import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/models/song.dart';
import '../../data/repositories/settings_repository.dart';
import 'remote/playback_headers.dart';

/// 一条音频缓存记录。
class SongCacheEntry {
  const SongCacheEntry({
    required this.songId,
    required this.quality,
    required this.fileName,
    required this.bytes,
    required this.title,
    required this.artist,
    required this.cachedAtMs,
    this.artworkUri,
  });

  final String songId;
  final String quality;
  final String fileName;
  final int bytes;
  final String title;
  final String artist;
  final String? artworkUri;
  final int cachedAtMs;

  Map<String, dynamic> toJson() => {
    'songId': songId,
    'quality': quality,
    'fileName': fileName,
    'bytes': bytes,
    'title': title,
    'artist': artist,
    'artworkUri': artworkUri,
    'cachedAtMs': cachedAtMs,
  };

  static SongCacheEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final songId = raw['songId']?.toString() ?? '';
    final fileName = raw['fileName']?.toString() ?? '';
    if (songId.isEmpty || fileName.isEmpty) return null;
    return SongCacheEntry(
      songId: songId,
      quality: raw['quality']?.toString() ?? '',
      fileName: fileName,
      bytes: (raw['bytes'] as num?)?.toInt() ?? 0,
      title: raw['title']?.toString() ?? '',
      artist: raw['artist']?.toString() ?? '',
      artworkUri: raw['artworkUri']?.toString(),
      cachedAtMs: (raw['cachedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// 音频缓存占用。
class SongCacheStats {
  const SongCacheStats({required this.count, required this.bytes});

  final int count;
  final int bytes;
}

/// 在线歌曲的本地音频缓存。
///
/// 缓存文件保存在应用私有目录 `audio_cache/`，按歌曲 ID + 音质建索引；
/// 离线播放时优先返回已有文件。缓存只在播放源已经解析成功后写入，
/// 不参与 URL 解析，因此不会改变在线播放链路。
class SongCacheService {
  SongCacheService._() : _directoryOverride = null, _dio = _createDio();

  @visibleForTesting
  SongCacheService.test({required Directory directory, Dio? dio})
    : _directoryOverride = directory,
      _dio = dio ?? _createDio();

  static final SongCacheService instance = SongCacheService._();

  static const String _folderName = 'audio_cache';
  static const String _indexFileName = 'index.json';

  final Directory? _directoryOverride;
  final Dio _dio;
  Directory? _directory;
  Future<void>? _loadFuture;
  final Map<String, SongCacheEntry> _entries = {};
  final Map<String, Future<SongCacheEntry?>> _inFlight = {};
  Future<void> _saveChain = Future<void>.value();
  int _generation = 0;

  static Dio _createDio() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(minutes: 5),
      sendTimeout: const Duration(seconds: 30),
      followRedirects: true,
    ),
  );

  Future<Directory> _cacheDirectory() async {
    final existing = _directory;
    if (existing != null) return existing;
    final base = _directoryOverride ?? await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}$_folderName');
    await dir.create(recursive: true);
    _directory = dir;
    return dir;
  }

  File _indexFile(Directory dir) =>
      File('${dir.path}${Platform.pathSeparator}$_indexFileName');

  File _fileForEntry(SongCacheEntry entry, Directory dir) =>
      File('${dir.path}${Platform.pathSeparator}${entry.fileName}');

  Future<void> _ensureLoaded() => _loadFuture ??= _load();

  Future<void> _load() async {
    final dir = await _cacheDirectory();
    final indexFile = _indexFile(dir);
    if (!await indexFile.exists()) return;
    try {
      final decoded = jsonDecode(await indexFile.readAsString());
      final list = decoded is Map ? decoded['entries'] : null;
      if (list is! List) return;
      for (final raw in list) {
        final entry = SongCacheEntry.fromJson(raw);
        if (entry == null) continue;
        if (!await _fileForEntry(entry, dir).exists()) continue;
        _entries[_entryKey(entry.songId, entry.quality)] = entry;
      }
    } catch (error) {
      debugPrint('[SongCache] 读取缓存索引失败: $error');
    }
  }

  String _entryKey(String songId, String quality) {
    final hash = sha1.convert(utf8.encode(songId)).toString();
    final safeQuality = quality.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return '${hash}_$safeQuality';
  }

  bool _isHttpUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  String _extensionFor(String url, String? contentType) {
    const allowed = {
      'mp3',
      'flac',
      'm4a',
      'aac',
      'ogg',
      'wav',
      'ape',
      'wma',
      'opus',
    };
    final path = Uri.tryParse(url)?.path ?? '';
    final dot = path.lastIndexOf('.');
    if (dot >= 0 && dot < path.length - 1) {
      final ext = path.substring(dot + 1).toLowerCase();
      if (allowed.contains(ext)) return ext;
    }
    final mime = (contentType ?? '').toLowerCase();
    if (mime.contains('flac')) return 'flac';
    if (mime.contains('mpeg') || mime.contains('mp3')) return 'mp3';
    if (mime.contains('mp4') || mime.contains('m4a')) return 'm4a';
    if (mime.contains('aac')) return 'aac';
    if (mime.contains('ogg')) return 'ogg';
    if (mime.contains('wav')) return 'wav';
    if (mime.contains('opus')) return 'opus';
    return 'mp3';
  }

  Future<SongCacheEntry?> _existingForSong(
    String songId,
    String quality,
    Directory dir,
  ) async {
    final exact = _entries[_entryKey(songId, quality)];
    if (exact != null && await _fileForEntry(exact, dir).exists()) {
      return exact;
    }
    for (final entry in _entries.values) {
      if (entry.songId == songId && await _fileForEntry(entry, dir).exists()) {
        return entry;
      }
    }
    return null;
  }

  /// 查询本地缓存；优先匹配当前音质，没有时回退到该歌曲任意已缓存音质。
  ///
  /// 缓存只是加速/离线优化：任何读取异常或文件损坏都返回 null，让播放器继续
  /// 走在线音源解析，绝不把播放链路卡在缓存上。
  Future<String?> lookup(String songId, String quality) async {
    try {
      await _ensureLoaded();
      final dir = await _cacheDirectory();
      final entry = await _existingForSong(songId, quality, dir);
      if (entry == null) return null;
      final file = _fileForEntry(entry, dir);
      if (!await _looksLikeAudio(file)) {
        _entries.remove(_entryKey(entry.songId, entry.quality));
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {}
        await _saveIndex();
        return null;
      }
      return file.path;
    } catch (error) {
      debugPrint('[SongCache] 查询缓存失败，回退在线音源: $error');
      return null;
    }
  }

  /// 检查文件头，避免把 200 的 HTML/JSON 错误页当作音频缓存。
  Future<bool> _looksLikeAudio(File file) async {
    try {
      final raf = await file.open();
      try {
        final bytes = await raf.read(16);
        if (bytes.length < 4) return false;
        // ID3v2 / MP3。
        if (bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33) {
          return true;
        }
        // FLAC。
        if (bytes[0] == 0x66 &&
            bytes[1] == 0x4C &&
            bytes[2] == 0x61 &&
            bytes[3] == 0x43) {
          return true;
        }
        // Ogg。
        if (bytes[0] == 0x4F &&
            bytes[1] == 0x67 &&
            bytes[2] == 0x67 &&
            bytes[3] == 0x53) {
          return true;
        }
        // WAV。
        if (bytes[0] == 0x52 &&
            bytes[1] == 0x49 &&
            bytes[2] == 0x46 &&
            bytes[3] == 0x46) {
          return true;
        }
        // M4A / MP4（ftyp 在偏移 4）。
        if (bytes.length >= 8 &&
            bytes[4] == 0x66 &&
            bytes[5] == 0x74 &&
            bytes[6] == 0x79 &&
            bytes[7] == 0x70) {
          return true;
        }
        // MPEG / ADTS 帧同步。
        if (bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0) return true;
        // APE。
        if (bytes[0] == 0x4D &&
            bytes[1] == 0x41 &&
            bytes[2] == 0x43 &&
            bytes[3] == 0x20) {
          return true;
        }
        // ASF / WMA。
        if (bytes[0] == 0x30 &&
            bytes[1] == 0x26 &&
            bytes[2] == 0xB2 &&
            bytes[3] == 0x75) {
          return true;
        }
        return false;
      } finally {
        await raf.close();
      }
    } catch (_) {
      return false;
    }
  }

  /// 缓存一首在线歌曲；已有缓存或并发请求会复用结果。
  Future<SongCacheEntry?> cacheSong({
    required Song song,
    required String quality,
    required String url,
    void Function(double progress)? onProgress,
  }) async {
    if (!song.isOnline || !_isHttpUrl(url)) return null;
    await _ensureLoaded();
    final dir = await _cacheDirectory();
    final existing = await _existingForSong(song.id, quality, dir);
    if (existing != null) return existing;

    final key = _entryKey(song.id, quality);
    final inFlight = _inFlight[key];
    if (inFlight != null) return inFlight;

    final future = _download(
      song: song,
      quality: quality,
      url: url,
      key: key,
      dir: dir,
      onProgress: onProgress,
    );
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<SongCacheEntry?> _download({
    required Song song,
    required String quality,
    required String url,
    required String key,
    required Directory dir,
    void Function(double progress)? onProgress,
  }) async {
    final generation = _generation;
    final temp = File('${dir.path}${Platform.pathSeparator}$key.part');
    try {
      if (await temp.exists()) await temp.delete();
      final headers = <String, String>{
        ...?buildPlaybackHeaders(
          remoteType: song.remoteType,
          remoteSourceId: song.remoteSourceId,
        ),
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
      };
      final response = await _dio.download(
        url,
        temp.path,
        options: Options(
          headers: headers,
          followRedirects: true,
          receiveTimeout: const Duration(minutes: 5),
          validateStatus: (status) =>
              status != null && status >= 200 && status < 300,
        ),
        onReceiveProgress: (received, total) {
          if (total > 0) onProgress?.call((received / total).clamp(0, 1));
        },
      );
      if (generation != _generation) {
        if (await temp.exists()) await temp.delete();
        return null;
      }
      if (!await temp.exists() || await temp.length() == 0) return null;
      final contentType =
          response.headers.value(Headers.contentTypeHeader)?.toLowerCase() ??
          '';
      if (contentType.startsWith('text/') ||
          contentType.contains('json') ||
          contentType.contains('html') ||
          contentType.contains('xml')) {
        await temp.delete();
        return null;
      }
      if (!await _looksLikeAudio(temp)) {
        await temp.delete();
        return null;
      }
      final ext = _extensionFor(
        url,
        response.headers.value(Headers.contentTypeHeader),
      );
      final fileName = '$key.$ext';
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
      final entry = SongCacheEntry(
        songId: song.id,
        quality: quality,
        fileName: fileName,
        bytes: await file.length(),
        title: song.title,
        artist: song.artist,
        artworkUri: song.artworkUri,
        cachedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      _entries[key] = entry;
      await _saveIndex();
      return entry;
    } catch (error) {
      debugPrint('[SongCache] 缓存失败 ${song.title}: $error');
      try {
        if (await temp.exists()) await temp.delete();
      } catch (_) {}
      return null;
    }
  }

  Future<void> _saveIndex() {
    final dir = _directory;
    if (dir == null) return Future<void>.value();
    final snapshot = _entries.values.map((entry) => entry.toJson()).toList();
    _saveChain = _saveChain
        .then((_) async {
          final indexFile = _indexFile(dir);
          final temp = File('${indexFile.path}.tmp');
          await temp.writeAsString(
            jsonEncode({'version': 1, 'entries': snapshot}),
            flush: true,
          );
          if (await indexFile.exists()) await indexFile.delete();
          await temp.rename(indexFile.path);
        })
        .catchError((Object error) {
          debugPrint('[SongCache] 写入缓存索引失败: $error');
        });
    return _saveChain;
  }

  /// 播放源解析成功后的自动缓存入口（设置关闭时直接返回）。
  Future<void> onPlaybackStarted(Song song, String quality, String url) async {
    if (!song.isOnline || !_isHttpUrl(url)) return;
    try {
      if (!await SettingsRepository().getAudioAutoCacheEnabled()) return;
    } catch (_) {
      // 设置读取失败时不自动缓存，避免意外产生后台下载。
      return;
    }
    await cacheSong(song: song, quality: quality, url: url);
  }

  Future<SongCacheStats> stats() async {
    await _ensureLoaded();
    final dir = await _cacheDirectory();
    var count = 0;
    var bytes = 0;
    var changed = false;
    final keys = _entries.keys.toList();
    for (final key in keys) {
      final entry = _entries[key]!;
      final file = _fileForEntry(entry, dir);
      if (await file.exists()) {
        count++;
        bytes += await file.length();
      } else {
        _entries.remove(key);
        changed = true;
      }
    }
    if (changed) await _saveIndex();
    return SongCacheStats(count: count, bytes: bytes);
  }

  Future<void> clear() async {
    await _ensureLoaded();
    _generation++;
    _entries.clear();
    final dir = await _cacheDirectory();
    if (await dir.exists()) {
      await for (final entity in dir.list()) {
        if (entity is File) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    }
    await _saveIndex();
  }
}
