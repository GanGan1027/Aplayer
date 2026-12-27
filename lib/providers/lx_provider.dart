import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../services/lx/lx_models.dart';
import '../services/lx/lx_playlist_codec.dart';
import '../services/lx/lx_playlist_store.dart';
import '../services/lx/lx_source_engine.dart';
import '../services/lx/lx_source_repository.dart';

/// LX 音源、歌单与聚合搜索相关状态。
class LxProvider extends ChangeNotifier {
  static const MethodChannel _exportChannel = MethodChannel(
    'com.md3music.md3music/lx_export',
  );

  final LxSourceRepository _sourceRepository = LxSourceRepository.instance;
  final LxPlaylistStore _playlistStore = LxPlaylistStore.instance;
  final Dio _http = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      responseType: ResponseType.plain,
      validateStatus: (_) => true,
      followRedirects: true,
    ),
  );

  List<LxSourceRecord> _sources = const [];
  List<LxPlaylist> _playlists = const [];
  bool _loaded = false;
  bool _loading = false;
  Future<void>? _loadFuture;

  List<LxSourceRecord> get sources => _sources;
  List<LxPlaylist> get playlists => _playlists;
  bool get isLoaded => _loaded;
  bool get isLoading => _loading;

  /// 当前启用的音源里，声明支持 `musicUrl` 的平台集合。
  Set<String> get supportedSources => {
    for (final source in _sources)
      if (source.enabled) ...source.supportedSources,
  };

  bool supportsSource(String source) => supportedSources.contains(source);

  Future<void> ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loadFuture ??= _load();
  }

  Future<void> _load() async {
    _loading = true;
    notifyListeners();
    try {
      await _sourceRepository.load();
      await _playlistStore.load();
      _sources = List.unmodifiable(_sourceRepository.sources);
      _playlists = List.unmodifiable(_playlistStore.playlists);
      _loaded = true;
    } finally {
      _loading = false;
      _loadFuture = null;
      notifyListeners();
    }
  }

  Future<void> reload() async {
    _sources = List.unmodifiable(await _sourceRepository.load(force: true));
    _playlists = List.unmodifiable(await _playlistStore.load(force: true));
    _loaded = true;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 自定义音源
  // ---------------------------------------------------------------------------

  Future<LxSourceRecord> importSourceScript({
    required String script,
    required String fileName,
    String? sourceUrl,
  }) async {
    final text = script.trim();
    if (text.length < 32) {
      throw const LxSourceException('脚本内容为空或过短，不是有效的音源');
    }
    if (text.length > 512 * 1024) {
      throw const LxSourceException('脚本超过 512KB 大小限制');
    }
    final metadata = LxSourceMetadata.parse(text, fallbackName: fileName);
    final probe = await LxSourceEngine.instance.probe(
      script: text,
      metadata: metadata,
      scriptId: 'probe_${text.hashCode}',
    );
    final record = await _sourceRepository.addOrUpdate(
      script: text,
      fileName: fileName,
      metadata: metadata,
      sourceUrl: sourceUrl,
      capabilities: probe.sources,
    );
    _sources = List.unmodifiable(await _sourceRepository.load(force: true));
    notifyListeners();
    return record;
  }

  Future<LxSourceRecord> importSourceFromUrl(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      throw const LxSourceException('请输入以 http:// 或 https:// 开头的音源地址');
    }
    final response = await _http.get<String>(uri.toString());
    if ((response.statusCode ?? 0) != 200) {
      throw LxSourceException('下载音源失败：HTTP ${response.statusCode}');
    }
    final text = response.data ?? '';
    if (text.length > 512 * 1024) {
      throw const LxSourceException('远端脚本超过 512KB 大小限制');
    }
    final segments = uri.pathSegments.where((e) => e.isNotEmpty).toList();
    final fileName = segments.isEmpty ? 'lx_source.js' : segments.last;
    return importSourceScript(
      script: text,
      fileName: fileName,
      sourceUrl: uri.toString(),
    );
  }

  Future<void> setSourceEnabled(String id, bool enabled) async {
    await _sourceRepository.setEnabled(id, enabled);
    _sources = List.unmodifiable(await _sourceRepository.load(force: true));
    notifyListeners();
  }

  Future<void> removeSource(String id) async {
    await _sourceRepository.remove(id);
    _sources = List.unmodifiable(await _sourceRepository.load(force: true));
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // LX 歌单
  // ---------------------------------------------------------------------------

  Future<LxPlaylist> importLxmc(List<int> bytes, {String? fileName}) async {
    final imported = LxPlaylistCodec.decode(bytes, fileName: fileName);
    final saved = await _playlistStore.importPlaylist(imported);
    _playlists = List.unmodifiable(await _playlistStore.load(force: true));
    notifyListeners();
    return saved;
  }

  Future<LxPlaylist> createPlaylist(String name) async {
    final playlist = await _playlistStore.createPlaylist(name);
    _playlists = List.unmodifiable(await _playlistStore.load(force: true));
    notifyListeners();
    return playlist;
  }

  Future<void> deletePlaylist(String id) async {
    await _playlistStore.deletePlaylist(id);
    _playlists = List.unmodifiable(await _playlistStore.load(force: true));
    notifyListeners();
  }

  Future<bool> addSongToPlaylist(
    String playlistId,
    Map<String, dynamic> raw,
  ) async {
    final added = await _playlistStore.addSong(playlistId, raw);
    if (added) {
      _playlists = List.unmodifiable(await _playlistStore.load(force: true));
      notifyListeners();
    }
    return added;
  }

  Future<void> removeSongFromPlaylist(String playlistId, String rawId) async {
    await _playlistStore.removeSong(playlistId, rawId);
    _playlists = List.unmodifiable(await _playlistStore.load(force: true));
    notifyListeners();
  }

  LxPlaylist? playlistById(String id) {
    for (final playlist in _playlists) {
      if (playlist.id == id) return playlist;
    }
    return null;
  }

  String playlistFileName(LxPlaylist playlist) {
    final safeName = playlist.name
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return 'lx_list_part_${safeName.isEmpty ? 'playlist' : safeName}.lxmc';
  }

  Future<File> exportPlaylistFile(LxPlaylist playlist) async {
    final temp = await getTemporaryDirectory();
    final file = File(
      '${temp.path}${Platform.pathSeparator}${playlistFileName(playlist)}',
    );
    await file.writeAsBytes(LxPlaylistCodec.encode(playlist), flush: true);
    return file;
  }

  /// 把 .lxmc 直接保存到系统下载目录（Android 10+ 为 Downloads 目录下的兼容导出子目录），
  /// 不依赖设备上是否存在可接收分享的文件管理器。
  Future<String> savePlaylistToDownloads(LxPlaylist playlist) async {
    if (!Platform.isAndroid) {
      final file = await exportPlaylistFile(playlist);
      return file.path;
    }
    final bytes = Uint8List.fromList(LxPlaylistCodec.encode(playlist));
    final result = await _exportChannel.invokeMethod<String>(
      'saveToDownloads',
      {'name': playlistFileName(playlist), 'bytes': bytes},
    );
    return result ?? '';
  }

  Future<void> sharePlaylist(LxPlaylist playlist) async {
    final file = await exportPlaylistFile(playlist);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/gzip')],
        subject: '歌单：${playlist.name}',
        text: '.lxmc 兼容歌单（gzip 压缩 JSON）',
      ),
    );
  }

  /// 仅用于调试/自动化测试。导出为普通 JSON Map，不写文件。
  Map<String, dynamic> playlistJson(LxPlaylist playlist) =>
      LxPlaylistCodec.encodeJson(playlist);
}
