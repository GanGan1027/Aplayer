import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../data/models/song.dart';
import '../lx/lx_music_mapper.dart';
import 'netease_auth.dart';

/// 网易云接口在未登录 / 权限不足时需要登录。
class NeteaseAuthRequiredException implements Exception {
  const NeteaseAuthRequiredException([this.message = '请先登录网易云音乐']);

  final String message;

  @override
  String toString() => message;
}

/// 网易云接口或网络错误。
class NeteaseContentException implements Exception {
  const NeteaseContentException(this.message, {this.code});

  final String message;
  final int? code;

  @override
  String toString() => message;
}

class NeteasePlaylistSummary {
  const NeteasePlaylistSummary({
    required this.id,
    required this.name,
    required this.trackCount,
    this.coverUrl,
    this.playCount,
    this.writable = true,
  });

  final String id;
  final String name;
  final String? coverUrl;
  final int trackCount;
  final int? playCount;

  /// 当前登录用户是否可以向这个歌单添加歌曲（收藏的歌单不可写）。
  final bool writable;
}

/// 网易云内容接口：排行榜、推荐歌单、歌单歌曲、每日推荐、喜欢的音乐、私人 FM。
///
/// 使用 music.163.com 的原始接口；歌曲统一映射为 `Song(source: 'wy')`，
/// 播放时仍由现有 LX 音源引擎解析 URL（需要用户启用支持 `wy` 的音源）。
class NeteaseContentService {
  NeteaseContentService._();

  static final NeteaseContentService instance = NeteaseContentService._();

  static const String _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
      'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: 'https://music.163.com',
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );

  Future<Map<String, dynamic>> _getJson(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final cookie = NeteaseAuth.instance.cookie;
    final cookieHeader = cookie == null || cookie.isEmpty
        ? 'os=pc; appver=2.9.7'
        : 'os=pc; appver=2.9.7; $cookie';
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: query,
        options: Options(
          headers: {
            'User-Agent': _userAgent,
            'Referer': 'https://music.163.com/',
            'Origin': 'https://music.163.com',
            'Cookie': cookieHeader,
            'Accept': 'application/json, text/plain, */*',
          },
        ),
      );
      final raw = response.data;
      final Map<String, dynamic> json;
      if (raw is Map) {
        json = Map<String, dynamic>.from(raw);
      } else if (raw is String) {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) {
          throw const NeteaseContentException('网易云返回格式异常');
        }
        json = Map<String, dynamic>.from(decoded);
      } else {
        throw const NeteaseContentException('网易云返回格式异常');
      }
      final code = _asInt(json['code']);
      if (code == 20001 || code == 301) {
        debugPrint('[NeteaseContent] $path 需要登录 (code=$code)');
        throw const NeteaseAuthRequiredException();
      }
      if (code != 200) {
        final msg = _str(json['message'] ?? json['msg']);
        debugPrint('[NeteaseContent] $path 失败 code=$code message=$msg');
        throw NeteaseContentException(
          '网易云接口错误（$code）${msg.isEmpty ? '' : '：$msg'}',
          code: code,
        );
      }
      return json;
    } on DioException catch (error) {
      debugPrint(
        '[NeteaseContent] $path 网络错误 ${error.type} ${error.message ?? ''}',
      );
      throw const NeteaseContentException('网络请求失败，请检查网络后重试');
    }
  }

  /// 表单 POST（写操作），响应处理与 [_getJson] 保持同一套登录/错误口径。
  Future<Map<String, dynamic>> _postForm(
    String path, {
    required Map<String, String> form,
  }) async {
    final cookie = NeteaseAuth.instance.cookie;
    final cookieHeader = cookie == null || cookie.isEmpty
        ? 'os=pc; appver=2.9.7'
        : 'os=pc; appver=2.9.7; $cookie';
    final csrf = _cookieValue(cookie, '__csrf');
    final data = <String, String>{
      ...form,
      if (csrf != null && csrf.isNotEmpty) 'csrf_token': csrf,
    };
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: data,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'User-Agent': _userAgent,
            'Referer': 'https://music.163.com/',
            'Origin': 'https://music.163.com',
            'Cookie': cookieHeader,
            'Accept': 'application/json, text/plain, */*',
          },
        ),
      );
      final raw = response.data;
      final Map<String, dynamic> json;
      if (raw is Map) {
        json = Map<String, dynamic>.from(raw);
      } else if (raw is String) {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) {
          throw const NeteaseContentException('网易云返回格式异常');
        }
        json = Map<String, dynamic>.from(decoded);
      } else {
        throw const NeteaseContentException('网易云返回格式异常');
      }
      final code = _asInt(json['code']);
      if (code == 20001 || code == 301) {
        debugPrint('[NeteaseContent] $path 需要登录 (code=$code)');
        throw const NeteaseAuthRequiredException();
      }
      if (code != 200) {
        final msg = _str(json['message'] ?? json['msg']);
        debugPrint('[NeteaseContent] $path 失败 code=$code message=$msg');
        throw NeteaseContentException(
          '网易云接口错误（$code）${msg.isEmpty ? '' : '：$msg'}',
          code: code,
        );
      }
      return json;
    } on DioException catch (error) {
      debugPrint(
        '[NeteaseContent] $path 网络错误 ${error.type} ${error.message ?? ''}',
      );
      throw const NeteaseContentException('网络请求失败，请检查网络后重试');
    }
  }

  /// 官方排行榜列表（/api/toplist/detail）。
  Future<List<NeteasePlaylistSummary>> fetchCharts() async {
    final json = await _getJson('/api/toplist/detail');
    final list = json['list'];
    if (list is! List) return const [];
    final result = <NeteasePlaylistSummary>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final id = _str(raw['id']);
      final name = _cleanText(_str(raw['name']));
      if (id.isEmpty || name.isEmpty) continue;
      result.add(
        NeteasePlaylistSummary(
          id: id,
          name: name,
          coverUrl: _neteasePicUrl(raw['coverImgUrl']),
          trackCount: _asInt(raw['trackCount']),
          playCount: _asInt(raw['playCount']),
        ),
      );
    }
    debugPrint('[NeteaseContent] charts=${result.length}');
    return result;
  }

  /// 推荐歌单（/api/personalized/playlist）。
  Future<List<NeteasePlaylistSummary>> fetchRecommendedPlaylists({
    int limit = 30,
  }) async {
    final json = await _getJson(
      '/api/personalized/playlist',
      query: {'limit': limit.clamp(1, 50)},
    );
    final list = json['result'];
    if (list is! List) return const [];
    final result = <NeteasePlaylistSummary>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final id = _str(raw['id']);
      final name = _cleanText(_str(raw['name']));
      if (id.isEmpty || name.isEmpty) continue;
      result.add(
        NeteasePlaylistSummary(
          id: id,
          name: name,
          coverUrl: _neteasePicUrl(raw['picUrl']),
          trackCount: _asInt(raw['trackCount']),
          playCount: _asInt(raw['playCount']),
        ),
      );
    }
    debugPrint('[NeteaseContent] recommendedPlaylists=${result.length}');
    return result;
  }

  /// 推荐新音乐（/api/personalized/newsong），未登录时作为每日推荐兜底。
  Future<List<Song>> fetchNewSongs({int limit = 30}) async {
    final json = await _getJson(
      '/api/personalized/newsong',
      query: {'limit': limit.clamp(1, 50)},
    );
    final list = json['result'];
    if (list is! List) return const [];
    final songs = <Song>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final songRaw = raw['song'] is Map ? raw['song'] : raw;
      final song = _songFromRaw(Map<String, dynamic>.from(songRaw));
      if (song != null) songs.add(song);
    }
    debugPrint('[NeteaseContent] newSongs=${songs.length}');
    return songs;
  }

  /// 搜索网易云歌曲（/api/search/get/web）。返回 `Song(source: wy)`，可直接走
  /// 现有 LX 音源引擎解析播放。
  Future<List<Song>> searchSongs(String query, {int limit = 20}) async {
    final keyword = query.trim();
    if (keyword.isEmpty) return const [];
    final json = await _getJson(
      '/api/search/get/web',
      query: {
        's': keyword,
        'type': 1,
        'offset': 0,
        'total': true,
        'limit': limit,
      },
    );
    final result = json['result'];
    final rawSongs = result is Map ? result['songs'] : null;
    final songs = <Song>[];
    if (rawSongs is List) {
      for (final raw in rawSongs) {
        if (raw is! Map) continue;
        final song = _songFromRaw(Map<String, dynamic>.from(raw));
        if (song != null) songs.add(song);
      }
    }
    debugPrint('[NeteaseContent] search "$keyword" -> ${songs.length}');
    return songs;
  }

  /// 每日推荐歌曲。登录后走 /api/v1/discovery/recommend/songs；接口无数据时
  /// 回退到公开的推荐新音乐，保证未登录也能看到网易云内容。
  Future<List<Song>> fetchDailySongs() async {
    if (NeteaseAuth.instance.isLoggedIn) {
      try {
        final json = await _getJson('/api/v1/discovery/recommend/songs');
        final songs = _parseDailySongs(json);
        if (songs.isNotEmpty) {
          debugPrint('[NeteaseContent] dailySongs=${songs.length}');
          return songs;
        }
      } catch (error) {
        debugPrint('[NeteaseContent] dailySongs failed: $error');
      }
    }
    return fetchNewSongs();
  }

  List<Song> _parseDailySongs(Map<String, dynamic> json) {
    final songs = <Song>[];
    final candidates = <Object?>[
      json['data'],
      json['recommend'],
      json['data'] is Map ? (json['data'] as Map)['dailySongs'] : null,
      json['recommend'] is Map
          ? (json['recommend'] as Map)['dailySongs']
          : null,
      json['dailySongs'],
    ];
    for (final candidate in candidates) {
      if (candidate is List) {
        for (final raw in candidate) {
          if (raw is! Map) continue;
          final songRaw = raw['song'] is Map ? raw['song'] : raw;
          final song = _songFromRaw(Map<String, dynamic>.from(songRaw));
          if (song != null && !songs.any((s) => s.id == song.id)) {
            songs.add(song);
          }
        }
      }
    }
    return songs;
  }

  /// 私人 FM（/api/v1/radio/get）。接口每次返回单曲，这里顺序取多首组成列表。
  Future<List<Song>> fetchFmSongs({int count = 5}) async {
    final songs = <Song>[];
    final seen = <String>{};
    Object? lastError;
    for (var i = 0; i < count; i++) {
      try {
        final json = await _getJson('/api/v1/radio/get');
        final data = json['data'];
        final rawList = data is List ? data : (data is Map ? [data] : const []);
        for (final raw in rawList) {
          if (raw is! Map) continue;
          final song = _songFromRaw(Map<String, dynamic>.from(raw));
          if (song != null && seen.add(song.id)) songs.add(song);
        }
        if (rawList.isEmpty) break;
      } catch (error) {
        lastError = error;
        if (songs.isNotEmpty) break;
      }
    }
    if (songs.isEmpty && lastError != null) {
      throw lastError;
    }
    debugPrint('[NeteaseContent] fmSongs=${songs.length}');
    return songs;
  }

  /// 歌单歌曲（/api/playlist/detail，返回 result.tracks 或 playlist.tracks）。
  Future<List<Song>> fetchPlaylistSongs(String playlistId) async {
    final json = await _getJson(
      '/api/playlist/detail',
      query: {'id': playlistId},
    );
    Map<String, dynamic>? playlist;
    if (json['result'] is Map) {
      playlist = Map<String, dynamic>.from(json['result']);
    } else if (json['playlist'] is Map) {
      playlist = Map<String, dynamic>.from(json['playlist']);
    }
    final tracks = playlist?['tracks'];
    final songs = <Song>[];
    if (tracks is List) {
      for (final raw in tracks) {
        if (raw is! Map) continue;
        final song = _songFromRaw(Map<String, dynamic>.from(raw));
        if (song != null) songs.add(song);
      }
    }
    if (songs.isEmpty) {
      // 某些歌单详情只返回 trackIds / 截断 tracks，用 v6 接口再补一次。
      final more = await _getJson(
        '/api/v6/playlist/detail',
        query: {'id': playlistId, 'n': 1000, 's': 8},
      );
      final rawTracks = more['playlist'] is Map
          ? (more['playlist'] as Map)['tracks']
          : null;
      if (rawTracks is List) {
        for (final raw in rawTracks) {
          if (raw is! Map) continue;
          final song = _songFromRaw(Map<String, dynamic>.from(raw));
          if (song != null) songs.add(song);
        }
      }
    }
    final name = _str(playlist?['name']);
    debugPrint(
      '[NeteaseContent] playlist id=$playlistId name=$name songs=${songs.length}',
    );
    if (songs.isEmpty) {
      throw const NeteaseContentException('该歌单没有可显示的歌曲');
    }
    return songs;
  }

  /// 当前登录用户的网易云歌单（/api/user/playlist）。
  Future<List<NeteasePlaylistSummary>> fetchUserPlaylists() async {
    if (!NeteaseAuth.instance.isLoggedIn) {
      throw const NeteaseAuthRequiredException();
    }
    var userId = NeteaseAuth.instance.userId;
    if (userId == null || userId.isEmpty) {
      await NeteaseAuth.instance.refreshProfile();
      userId = NeteaseAuth.instance.userId;
    }
    if (userId == null || userId.isEmpty) {
      throw const NeteaseAuthRequiredException('无法获取网易云用户 ID，请重新登录');
    }
    final json = await _getJson(
      '/api/user/playlist',
      query: {'uid': userId, 'limit': 1000, 'offset': 0},
    );
    final list = json['playlist'];
    if (list is! List) {
      throw const NeteaseContentException('无法读取网易云歌单列表');
    }
    final result = <NeteasePlaylistSummary>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final id = _str(raw['id']);
      final name = _cleanText(_str(raw['name']));
      if (id.isEmpty || name.isEmpty) continue;
      final creator = raw['creator'];
      final ownerId = _str(
        raw['userId'] ?? (creator is Map ? creator['userId'] : null),
      );
      result.add(
        NeteasePlaylistSummary(
          id: id,
          name: name,
          coverUrl: _neteasePicUrl(raw['coverImgUrl'] ?? raw['picUrl']),
          trackCount: _asInt(raw['trackCount']),
          playCount: _asInt(raw['playCount']),
          writable: ownerId.isEmpty || ownerId == userId,
        ),
      );
    }
    debugPrint('[NeteaseContent] userPlaylists=$result (uid=$userId)');
    return result;
  }

  /// 把歌曲加入当前账号的网易云在线歌单。
  ///
  /// 上游 `/api/playlist/manipulate/tracks`（NeteaseCloudMusicApi 的
  /// `playlist_tracks` 同款）：`trackIds` 是 JSON 数组字符串，`imme=true`。
  Future<void> addSongsToPlaylist({
    required String playlistId,
    required List<String> songIds,
  }) async {
    if (!NeteaseAuth.instance.isLoggedIn) {
      throw const NeteaseAuthRequiredException();
    }
    final pid = playlistId.trim();
    final ids = songIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList();
    if (pid.isEmpty || ids.isEmpty) {
      throw const NeteaseContentException('歌单或歌曲参数无效');
    }

    Future<Map<String, dynamic>> request(List<String> trackIds) {
      return _postForm(
        '/api/playlist/manipulate/tracks',
        form: {
          'op': 'add',
          'pid': pid,
          'trackIds': jsonEncode(trackIds),
          'imme': 'true',
        },
      );
    }

    try {
      await request(ids);
    } on NeteaseContentException catch (error) {
      // 与上游 API 模块一致：512 时带上重复 id 再试一次。
      if (error.code == 512) {
        await request([...ids, ...ids]);
      } else {
        rethrow;
      }
    }
    debugPrint(
      '[NeteaseContent] add songs to playlist=$pid count=${ids.length}',
    );
  }

  /// 当前账号“我喜欢的音乐”歌单 ID（用户歌单中 specialType=5 的条目）。
  Future<String> fetchLikedPlaylistId() async {
    if (!NeteaseAuth.instance.isLoggedIn) {
      throw const NeteaseAuthRequiredException();
    }
    var userId = NeteaseAuth.instance.userId;
    if (userId == null || userId.isEmpty) {
      await NeteaseAuth.instance.refreshProfile();
      userId = NeteaseAuth.instance.userId;
    }
    if (userId == null || userId.isEmpty) {
      throw const NeteaseAuthRequiredException('无法获取网易云用户 ID，请重新登录');
    }
    final json = await _getJson(
      '/api/user/playlist',
      query: {'uid': userId, 'limit': 1000, 'offset': 0},
    );
    final list = json['playlist'];
    if (list is! List) {
      throw const NeteaseContentException('无法读取网易云歌单列表');
    }
    Map<String, dynamic>? liked;
    for (final raw in list) {
      if (raw is! Map) continue;
      if (_asInt(raw['specialType']) == 5) {
        liked = Map<String, dynamic>.from(raw);
        break;
      }
    }
    if (liked == null) {
      for (final raw in list) {
        if (raw is! Map) continue;
        final name = _str(raw['name']);
        if (name.contains('喜欢的音乐')) {
          liked = Map<String, dynamic>.from(raw);
          break;
        }
      }
    }
    final likedId = _str(liked?['id']);
    if (likedId.isEmpty) {
      throw const NeteaseContentException('未找到“我喜欢的音乐”歌单');
    }
    return likedId;
  }

  /// 我喜欢的音乐：先取用户歌单中 specialType=5 的条目，再取其歌曲。
  Future<List<Song>> fetchLikedSongs() async {
    final likedId = await fetchLikedPlaylistId();
    final songs = await fetchPlaylistSongs(likedId);
    debugPrint(
      '[NeteaseContent] liked playlist=$likedId songs=${songs.length}',
    );
    return songs;
  }

  /// 直接从网易云解析歌曲播放地址。
  ///
  /// 优先走官方 `/api/song/enhance/player/url/v1`，带登录 Cookie 时可拿到账号
  /// 对应音质；失败返回 null，由调用方回退到 LX 音源脚本。
  Future<String?> fetchSongUrl({
    required String songId,
    required String level,
    String encodeType = 'mp3',
  }) async {
    final id = songId.trim();
    if (id.isEmpty) return null;
    try {
      final json = await _postForm(
        '/api/song/enhance/player/url/v1',
        form: {'ids': '[$id]', 'level': level, 'encodeType': encodeType},
      );
      final data = json['data'];
      if (data is List && data.isNotEmpty) {
        final first = data.first;
        if (first is Map) {
          final code = first['code'];
          if (code is num && code != 200) return null;
          // VIP 账号不可用或未登录时官方接口会返回 30 秒试听片段。
          // 试听地址不能当成正式播放源，交给调用方回退到 LX 音源。
          final trial = first['freeTrialInfo'];
          if ((trial is Map && trial.isNotEmpty) ||
              (trial is List && trial.isNotEmpty)) {
            debugPrint('[NeteaseContent] 直链是试听片段，回退音源 song=$id');
            return null;
          }
          final url = first['url']?.toString().trim() ?? '';
          if (url.isNotEmpty) return url;
        }
      }
    } catch (error) {
      debugPrint('[NeteaseContent] 直链解析失败 song=$id: $error');
    }
    return null;
  }

  /// 添加或移除当前账号“我喜欢的音乐”中的歌曲。
  Future<void> setSongLiked({
    required String songId,
    required bool liked,
  }) async {
    if (!NeteaseAuth.instance.isLoggedIn) {
      throw const NeteaseAuthRequiredException();
    }
    final id = songId.trim();
    if (id.isEmpty) {
      throw const NeteaseContentException('歌曲 ID 无效');
    }
    var userId = NeteaseAuth.instance.userId;
    if (userId == null || userId.isEmpty) {
      await NeteaseAuth.instance.refreshProfile();
      userId = NeteaseAuth.instance.userId;
    }
    if (userId == null || userId.isEmpty) {
      throw const NeteaseAuthRequiredException('无法获取网易云用户 ID，请重新登录');
    }
    await _postForm(
      '/api/song/like',
      form: {'trackId': id, 'userid': userId, 'like': liked ? 'true' : 'false'},
    );
    debugPrint('[NeteaseContent] ${liked ? 'like' : 'unlike'} song=$id');
  }

  Song? _songFromRaw(Map<String, dynamic> raw) {
    final id = _str(raw['id']);
    final name = _cleanText(_str(raw['name']));
    if (id.isEmpty || name.isEmpty) return null;

    final artistNames = <String>[];
    final artistsRaw = raw['ar'] ?? raw['artists'];
    if (artistsRaw is List) {
      for (final artist in artistsRaw) {
        if (artist is! Map) continue;
        final n = _cleanText(_str(artist['name']));
        if (n.isNotEmpty) artistNames.add(n);
      }
    }

    final albumRaw = raw['al'] ?? raw['album'];
    final album = albumRaw is Map
        ? Map<String, dynamic>.from(albumRaw)
        : const <String, dynamic>{};
    final albumName = _cleanText(_str(album['name']));
    final picRaw = album['picUrl'] ?? raw['picUrl'];
    final durationMs = _asInt(raw['dt'] ?? raw['duration']);
    final rawId = 'wy_$id';

    final info = <String, dynamic>{
      'id': rawId,
      'name': name,
      'singer': artistNames.join('、'),
      'source': 'wy',
      'interval': _formatSeconds((durationMs / 1000).round()),
      'meta': <String, dynamic>{
        'songId': id,
        'albumName': albumName,
        if (_str(album['id']).isNotEmpty) 'albumId': _str(album['id']),
        'picUrl': _neteasePicUrl(picRaw),
        'qualitys': <Map<String, dynamic>>[],
        '_qualitys': <String, dynamic>{},
      },
    };
    return LxMusicMapper.toSong(info);
  }

  String _cleanText(String value) => value
      .replaceAll('\u00a0', ' ')
      .replaceAll('\u200b', '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  String _str(Object? value) => value == null ? '' : value.toString().trim();

  String? _cookieValue(String? cookie, String name) {
    if (cookie == null || cookie.isEmpty) return null;
    for (final part in cookie.split(';')) {
      final index = part.indexOf('=');
      if (index <= 0) continue;
      if (part.substring(0, index).trim() == name) {
        return part.substring(index + 1).trim();
      }
    }
    return null;
  }

  int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) {
      return int.tryParse(value.trim()) ??
          double.tryParse(value.trim())?.round() ??
          0;
    }
    return 0;
  }

  String? _formatSeconds(int seconds) {
    if (seconds <= 0) return null;
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$secs';
  }

  String? _neteasePicUrl(Object? raw) {
    final text = _str(raw);
    if (text.isEmpty) return null;
    var url = text;
    if (url.startsWith('http://')) {
      url = 'https://${url.substring(7)}';
    }
    if (!url.contains('param=')) {
      url = '$url${url.contains('?') ? '&' : '?'}param=300y300';
    }
    return url;
  }
}
