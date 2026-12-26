import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../data/models/song.dart';
import 'netease_auth.dart';
import 'netease_track_matcher.dart';

/// 网易云官方歌词接口。
///
/// 使用 `/api/song/lyric?id=<id>&lv=-1&kv=-1&tv=-1&rv=-1`：返回普通 LRC、
/// 翻译（tlyric）和罗马音（romalrc）。`rv=-1` 必须带上，否则接口不会返回
/// `romalrc`（《海阔天空》粤语注音、《Lemon》日文罗马音都会缺失）。
/// 从网易云歌词接口解析出的纯文本歌词。
class NeteaseLyric {
  const NeteaseLyric({
    required this.content,
    this.translatedContent,
    this.romaContent,
  });

  final String content;
  final String? translatedContent;
  final String? romaContent;

  String get displayLyric => content;
  bool get isEmpty => content.trim().isEmpty;
}

class NeteaseLyricsService {
  NeteaseLyricsService._();

  static final NeteaseLyricsService instance = NeteaseLyricsService._();

  /// 自动取词开关。生产默认开启；Flutter widget 测试在 `testExecutable` 中
  /// 关闭，避免在 FakeAsync 测试环境里发起真实网易云请求并残留定时器。
  static bool autoFetchEnabled = true;

  static const String _desktopUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0 Safari/537.36';

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {
        'User-Agent': _desktopUa,
        'Referer': 'https://music.163.com/',
        'Origin': 'https://music.163.com',
        'Accept': 'application/json,text/plain,*/*',
      },
    ),
  );

  /// 为 App 内歌曲取网易云歌词。网易云 LX 歌曲用精确 ID；其他平台歌曲
  /// 先按歌名/歌手/时长匹配网易云曲目。匹配不到或无歌词返回 null。
  Future<NeteaseLyric?> fetchForSong(Song song, {int? durationMs}) async {
    if (!autoFetchEnabled) return null;
    if (!NeteaseAuth.instance.isLoaded) {
      try {
        await NeteaseAuth.instance.load();
      } catch (_) {
        // 登录态不可用时仍可按公开接口取词。
      }
    }
    final effectiveDuration = durationMs ?? song.duration.inMilliseconds;
    var id = NeteaseTrackMatcher.exactIdForSong(song);
    if (id == null) {
      final match = await NeteaseTrackMatcher.findBest(
        title: song.title,
        artist: song.artist,
        durationMs: effectiveDuration,
      );
      if (match == null) {
        debugPrint(
          '[NeteaseLyrics] no match title=${song.title} artist=${song.artist} '
          'duration=$effectiveDuration',
        );
        return null;
      }
      id = match.id;
      debugPrint(
        '[NeteaseLyrics] matched id=$id title=${match.title} '
        'artist=${match.artist} duration=${match.durationMs} '
        '(song duration=$effectiveDuration)',
      );
    } else {
      debugPrint('[NeteaseLyrics] exact id=$id');
    }
    return _fetchById(id);
  }

  Future<NeteaseLyric?> _fetchById(String id) async {
    try {
      final response = await _dio.get<String>(
        'https://music.163.com/api/song/lyric',
        queryParameters: {'id': id, 'lv': -1, 'kv': -1, 'tv': -1, 'rv': -1},
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          headers: {'Cookie': _cookieHeader()},
        ),
      );
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        debugPrint('[NeteaseLyrics] fetch HTTP $status id=$id');
        return null;
      }
      final decoded = jsonDecode(response.data ?? '');
      if (decoded is! Map) {
        debugPrint('[NeteaseLyrics] malformed response id=$id');
        return null;
      }
      final json = Map<String, dynamic>.from(decoded);
      final code = json['code'];
      if (code != 200) {
        debugPrint('[NeteaseLyrics] fetch code=$code id=$id');
        return null;
      }
      final lrc = _textOf(json['lrc']);
      if (lrc.isEmpty) {
        debugPrint('[NeteaseLyrics] empty lrc id=$id');
        return null;
      }
      final translation = _textOf(json['tlyric']);
      final roma = _textOf(json['romalrc']);
      debugPrint(
        '[NeteaseLyrics] fetched id=$id lrc=${lrc.length} '
        'trans=${translation.length} roma=${roma.length}',
      );
      return NeteaseLyric(
        content: lrc,
        translatedContent: translation.isEmpty ? null : translation,
        romaContent: roma.isEmpty ? null : roma,
      );
    } catch (error) {
      debugPrint('[NeteaseLyrics] fetch failed id=$id: $error');
      return null;
    }
  }

  static String _textOf(Object? node) {
    if (node is Map) {
      final value = node['lyric'];
      if (value is String) return value.trim();
    }
    return '';
  }

  static String _cookieHeader() {
    final cookie = NeteaseAuth.instance.cookie?.trim();
    const base = 'os=pc; appver=2.9.7';
    if (cookie == null || cookie.isEmpty) return base;
    return '$base; $cookie';
  }
}
