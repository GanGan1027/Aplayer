import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../../data/models/song.dart';
import '../netease/netease_auth.dart';
import 'lx_models.dart';
import 'lx_music_mapper.dart';

class LxPlatformResult {
  final String source;
  final List<Song> songs;
  final String? error;

  const LxPlatformResult({
    required this.source,
    required this.songs,
    this.error,
  });

  String get label => lxSourceLabel(source);

  bool get hasError => error != null && error!.isNotEmpty;
}

/// 酷我 / QQ / 网易云 / 咪咕 四个平台的聚合搜索。
///
/// 这里直连各平台的公开搜索接口，不依赖 LX 自定义源；自定义源只负责拿到
/// 歌曲后解析可播放 URL。搜索结果是 MusicInfo 兼容结构，因此可以存入
/// `.lxmc` 歌单并交给兼容应用继续使用。
class LxSearchService {
  LxSearchService._();

  static final LxSearchService instance = LxSearchService._();

  static const String _desktopUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0 Safari/537.36';

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 10),
      headers: const {
        'User-Agent': _desktopUa,
        'Accept': 'application/json,text/plain,*/*',
      },
    ),
  );

  Future<List<LxPlatformResult>> searchAll(
    String query, {
    List<String> sources = kLxOnlineSources,
    int limit = 20,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final selected = sources.where(kLxOnlineSources.contains).toList();
    return Future.wait(
      selected.map((source) => _searchOneSource(source, q, limit)),
    );
  }

  Future<LxPlatformResult> _searchOneSource(
    String source,
    String query,
    int limit,
  ) async {
    try {
      final songs = switch (source) {
        'kw' => await _searchKuwo(query, limit),
        'tx' => await _searchQQ(query, limit),
        'wy' => await _searchNetEase(query, limit),
        'mg' => await _searchMigu(query, limit),
        _ => <Song>[],
      };
      final seen = <String>{};
      final unique = <Song>[];
      for (final song in songs) {
        if (unique.length >= limit) break;
        if (seen.add(song.id)) unique.add(song);
      }
      return LxPlatformResult(source: source, songs: unique);
    } catch (error) {
      return LxPlatformResult(
        source: source,
        songs: const [],
        error: _humanError(error),
      );
    }
  }

  String _humanError(Object error) {
    if (error is DioException) {
      final type = error.type;
      if (type == DioExceptionType.connectionTimeout ||
          type == DioExceptionType.receiveTimeout ||
          type == DioExceptionType.sendTimeout) {
        return '请求超时';
      }
      final code = error.response?.statusCode;
      if (code != null) return 'HTTP $code';
      return '网络不可用';
    }
    if (error is FormatException) return '接口返回格式异常';
    return error.toString();
  }

  Future<Map<String, dynamic>> _getJson(
    String url, {
    Map<String, dynamic>? headers,
    int attempts = 2,
  }) async {
    Object? lastError;
    for (var i = 0; i < attempts; i++) {
      try {
        final response = await _dio.get<dynamic>(
          url,
          options: Options(
            responseType: ResponseType.plain,
            headers: headers,
            validateStatus: (_) => true,
          ),
        );
        final status = response.statusCode ?? 0;
        final data = response.data;
        if (status < 200 || status >= 300) {
          throw FormatException('HTTP $status');
        }
        final decoded = data is String ? jsonDecode(data) : data;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
        throw const FormatException('response is not an object');
      } catch (error) {
        lastError = error;
        if (i + 1 < attempts) {
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
      }
    }
    throw lastError ?? const FormatException('empty response');
  }

  // ---------------------------------------------------------------------------
  // 酷我
  // ---------------------------------------------------------------------------
  Future<List<Song>> _searchKuwo(String query, int limit) async {
    final uri = Uri.https('search.kuwo.cn', '/r.s', {
      'client': 'kt',
      'all': query,
      'pn': '0',
      'rn': '${limit.clamp(1, 30)}',
      'uid': '794762570',
      'ver': 'kwplayer_ar_9.2.2.1',
      'vipver': '1',
      'show_copyright_off': '1',
      'newver': '1',
      'ft': 'music',
      'cluster': '0',
      'strategy': '2012',
      'encoding': 'utf8',
      'rformat': 'json',
      'vermerge': '1',
      'mobi': '1',
      'issubtitle': '1',
    });
    final json = await _getJson(
      uri.toString(),
      headers: {'Referer': 'https://www.kuwo.cn/'},
    );
    final list = json['abslist'];
    if (list is! List) return const [];
    final result = <Song>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      final songmid = _str(item['MUSICRID']).replaceFirst('MUSIC_', '').trim();
      if (songmid.isEmpty) continue;
      final duration = _asInt(item['DURATION']);
      final name = _cleanText(_str(item['SONGNAME']));
      if (name.isEmpty) continue;
      final singer = _cleanText(_str(item['ARTIST']));
      final albumName = _cleanText(_str(item['ALBUM']));
      final albumId = _str(item['ALBUMID']);
      final picShort = _str(item['web_albumpic_short']);
      final picUrl = picShort.isEmpty
          ? null
          : 'https://img4.kuwo.cn/star/albumcover/$picShort';
      final qualities = _kuwoQualities(item);
      final rawInfo = _musicInfo(
        source: 'kw',
        rawId: 'kw_$songmid',
        name: name,
        singer: singer,
        albumName: albumName,
        albumId: albumId,
        picUrl: picUrl,
        interval: _formatSeconds(duration),
        songmid: songmid,
        qualities: qualities.qualitys,
        qualityMap: qualities.qualityMap,
      );
      result.add(LxMusicMapper.toSong(rawInfo));
    }
    return result;
  }

  ({List<Map<String, dynamic>> qualitys, Map<String, dynamic> qualityMap})
  _kuwoQualities(Map<String, dynamic> item) {
    final qualitys = <Map<String, dynamic>>[];
    final qualityMap = <String, dynamic>{};
    final nminfo = _str(item['N_MINFO']).isNotEmpty
        ? _str(item['N_MINFO'])
        : _str(item['MINFO']);
    final regex = RegExp(
      r'level:(\w+),bitrate:(\d+),format:(\w+),size:([\w.]+)',
      caseSensitive: false,
    );
    for (final match in regex.allMatches(nminfo)) {
      final bitrate = match.group(2) ?? '';
      final size = match.group(4);
      String? type;
      if (bitrate == '4000' || bitrate == '2000') {
        type = bitrate == '4000' ? 'flac24bit' : 'flac';
      } else if (bitrate == '320') {
        type = '320k';
      } else if (bitrate == '128') {
        type = '128k';
      }
      if (type == null || qualityMap.containsKey(type)) continue;
      qualitys.add({'type': type, 'size': size});
      qualityMap[type] = {'size': size};
    }
    if (qualityMap.isEmpty) {
      for (final type in const ['128k', '320k', 'flac', 'flac24bit']) {
        qualitys.add({'type': type, 'size': null});
        qualityMap[type] = {'size': null};
      }
    }
    return (qualitys: qualitys, qualityMap: qualityMap);
  }

  // ---------------------------------------------------------------------------
  Future<List<Song>> _searchQQ(String query, int limit) async {
    final uri = Uri.https('c.y.qq.com', '/soso/fcgi-bin/client_search_cp', {
      'w': query,
      'p': '1',
      'n': '${limit.clamp(1, 30)}',
      'format': 'json',
      'cr': '1',
      'new_json': '1',
    });
    final json = await _getJson(
      uri.toString(),
      headers: {'Referer': 'https://y.qq.com/'},
    );
    final data = json['data'];
    if (data is! Map) return const [];
    final songSection = data['song'];
    if (songSection is! Map) return const [];
    final list = songSection['list'];
    if (list is! List) return const [];
    final result = <Song>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      final mid = _str(item['mid']);
      if (mid.isEmpty) continue;
      final name = _cleanText(_str(item['name'] ?? item['title']));
      if (name.isEmpty) continue;
      final singers = item['singer'];
      final singerNames = <String>[];
      if (singers is List) {
        for (final singer in singers) {
          if (singer is Map) {
            final n = _str(singer['name']);
            if (n.isNotEmpty) singerNames.add(n);
          }
        }
      }
      final singer = _cleanText(singerNames.join('、'));
      final album = item['album'] is Map
          ? Map<String, dynamic>.from(item['album'] as Map)
          : const <String, dynamic>{};
      final albumName = _cleanText(_str(album['name']));
      final albumMid = _str(album['mid']);
      final albumId = album['id'];
      final file = item['file'] is Map
          ? Map<String, dynamic>.from(item['file'] as Map)
          : const <String, dynamic>{};
      final strMediaMid = _str(file['media_mid']);
      final qualitys = <Map<String, dynamic>>[];
      final qualityMap = <String, dynamic>{};

      void addQuality(String type, Object? size) {
        final bytes = _asInt(size);
        if (bytes <= 0) return;
        final text = _formatBytes(bytes);
        qualitys.add({'type': type, 'size': text});
        qualityMap[type] = {'size': text};
      }

      addQuality('128k', file['size_128mp3'] ?? file['size_128']);
      addQuality('320k', file['size_320mp3'] ?? file['size_320']);
      addQuality('flac', file['size_flac']);
      addQuality('flac24bit', file['size_hires']);
      if (qualitys.isEmpty) {
        for (final type in const ['128k', '320k', 'flac', 'flac24bit']) {
          qualitys.add({'type': type, 'size': null});
          qualityMap[type] = {'size': null};
        }
      }

      final interval = _asInt(item['interval']);
      String? picUrl;
      if (albumMid.isNotEmpty && albumMid != '空') {
        picUrl =
            'https://y.gtimg.cn/music/photo_new/T002R500x500M000$albumMid.jpg';
      } else if (singers is List &&
          singers.isNotEmpty &&
          singers.first is Map) {
        final singerMid = _str((singers.first as Map)['mid']);
        if (singerMid.isNotEmpty) {
          picUrl =
              'https://y.gtimg.cn/music/photo_new/T001R500x500M000$singerMid.jpg';
        }
      }

      final rawInfo = _musicInfo(
        source: 'tx',
        rawId: 'tx_$mid',
        name: name,
        singer: singer,
        albumName: albumName,
        albumId: albumId?.toString(),
        picUrl: picUrl,
        interval: _formatSeconds(interval),
        songmid: mid,
        qualities: qualitys,
        qualityMap: qualityMap,
        extraMeta: {
          'strMediaMid': strMediaMid,
          if (item['id'] != null) 'id': item['id'],
          'albumMid': albumMid,
        },
      );
      result.add(LxMusicMapper.toSong(rawInfo));
    }
    return result;
  }

  // ---------------------------------------------------------------------------
  // 网易云音乐
  // ---------------------------------------------------------------------------
  Future<List<Song>> _searchNetEase(String query, int limit) async {
    final uri = Uri.https('music.163.com', '/api/cloudsearch/pc', {
      's': query,
      'type': '1',
      'offset': '0',
      'total': 'true',
      'limit': '${limit.clamp(1, 30)}',
    });
    final json = await _getJson(
      uri.toString(),
      headers: {
        'Referer': 'https://music.163.com/',
        'Cookie': NeteaseAuth.instance.cookie == null
            ? 'os=pc; appver=2.9.7'
            : 'os=pc; appver=2.9.7; ${NeteaseAuth.instance.cookie}',
      },
    );
    final resultNode = json['result'];
    if (resultNode is! Map) return const [];
    final list = resultNode['songs'];
    if (list is! List) return const [];
    final result = <Song>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      final songId = _str(item['id']);
      if (songId.isEmpty) continue;
      final name = _cleanText(_str(item['name']));
      if (name.isEmpty) continue;
      final artistNames = <String>[];
      final artists = item['ar'] ?? item['artists'];
      if (artists is List) {
        for (final artist in artists) {
          if (artist is Map) {
            final n = _str(artist['name']);
            if (n.isNotEmpty) artistNames.add(n);
          }
        }
      }
      final singer = _cleanText(artistNames.join('、'));
      final rawAlbum = item['al'] ?? item['album'];
      final album = rawAlbum is Map
          ? Map<String, dynamic>.from(rawAlbum)
          : const <String, dynamic>{};
      final albumName = _cleanText(_str(album['name']));
      final picUrl = _neteasePicUrl(album['picUrl']);
      final durationMs = _asInt(item['dt'] ?? item['duration']);
      final qualities = <Map<String, dynamic>>[];
      final qualityMap = <String, dynamic>{};
      for (final type in const ['128k', '320k', 'flac', 'flac24bit']) {
        final size = switch (type) {
          '320k' => item['h'] is Map ? (item['h'] as Map)['size'] : null,
          'flac' => item['sq'] is Map ? (item['sq'] as Map)['size'] : null,
          'flac24bit' => item['hr'] is Map ? (item['hr'] as Map)['size'] : null,
          _ => item['l'] is Map ? (item['l'] as Map)['size'] : null,
        };
        final sizeText = size == null ? null : _formatBytes(_asInt(size));
        qualities.add({'type': type, 'size': sizeText});
        qualityMap[type] = {'size': sizeText};
      }
      final rawInfo = _musicInfo(
        source: 'wy',
        rawId: 'wy_$songId',
        name: name,
        singer: singer,
        albumName: albumName,
        albumId: album['id']?.toString(),
        picUrl: picUrl,
        interval: _formatSeconds((durationMs / 1000).round()),
        songmid: songId,
        qualities: qualities,
        qualityMap: qualityMap,
      );
      result.add(LxMusicMapper.toSong(rawInfo));
    }
    return result;
  }

  // ---------------------------------------------------------------------------
  // 咪咕音乐
  // ---------------------------------------------------------------------------
  Future<List<Song>> _searchMigu(String query, int limit) async {
    const searchSwitch =
        '{"song":1,"album":0,"singer":0,"tagSong":0,"mvSong":0,'
        '"songlist":0,"bestShow":1}';
    final uri = Uri.https(
      'pd.musicapp.migu.cn',
      '/MIGUM2.0/v1.0/content/search_all.do',
      {
        'ua': 'Android_migu',
        'version': '5.0.1',
        'text': query,
        'pageNo': '1',
        'pageSize': '${limit.clamp(1, 30)}',
        'searchSwitch': searchSwitch,
      },
    );
    final json = await _getJson(uri.toString());
    final data = json['songResultData'];
    if (data is! Map) return const [];
    final rawList = data['result'];
    if (rawList is! List) return const [];
    final flattened = <Map<String, dynamic>>[];
    for (final entry in rawList) {
      if (entry is Map) {
        flattened.add(Map<String, dynamic>.from(entry));
      } else if (entry is List) {
        for (final nested in entry) {
          if (nested is Map) flattened.add(Map<String, dynamic>.from(nested));
        }
      }
    }
    final result = <Song>[];
    for (final item in flattened) {
      final songmid = _str(item['songId']).isNotEmpty
          ? _str(item['songId'])
          : _str(item['id']);
      final copyrightId = _str(item['copyrightId']);
      if (songmid.isEmpty || copyrightId.isEmpty) continue;
      final name = _cleanText(_str(item['name']));
      if (name.isEmpty) continue;
      final artistNames = <String>[];
      final singers = item['singers'];
      if (singers is List) {
        for (final singer in singers) {
          if (singer is Map) {
            final n = _str(singer['name']);
            if (n.isNotEmpty) artistNames.add(n);
          }
        }
      }
      final singer = _cleanText(artistNames.join('、'));
      final albums = item['albums'];
      final album = albums is List && albums.isNotEmpty && albums.first is Map
          ? Map<String, dynamic>.from(albums.first as Map)
          : const <String, dynamic>{};
      final albumName = _cleanText(_str(album['name']));
      final img = _miguPic(item['imgItems']);
      final qualitys = <Map<String, dynamic>>[];
      final qualityMap = <String, dynamic>{};
      final formats = item['newRateFormats'];
      if (formats is List) {
        for (final rawFormat in formats) {
          if (rawFormat is! Map) continue;
          final type = switch (_str(rawFormat['formatType'])) {
            'PQ' => '128k',
            'HQ' => '320k',
            'SQ' => 'flac',
            'ZQ' => 'flac24bit',
            _ => null,
          };
          if (type == null || qualityMap.containsKey(type)) continue;
          final bytes = _asInt(rawFormat['size'] ?? rawFormat['androidSize']);
          final size = bytes > 0 ? _formatBytes(bytes) : null;
          qualitys.add({'type': type, 'size': size});
          qualityMap[type] = {'size': size};
        }
      }
      if (qualitys.isEmpty) {
        for (final type in const ['128k', '320k', 'flac', 'flac24bit']) {
          qualitys.add({'type': type, 'size': null});
          qualityMap[type] = {'size': null};
        }
      }
      final rawInfo = _musicInfo(
        source: 'mg',
        rawId: 'mg_$songmid',
        name: name,
        singer: singer,
        albumName: albumName,
        albumId: album['id']?.toString(),
        picUrl: img,
        interval: null,
        songmid: songmid,
        qualities: qualitys,
        qualityMap: qualityMap,
        extraMeta: {
          'copyrightId': copyrightId,
          'lrcUrl': item['lyricUrl'],
          'mrcUrl': item['mrcurl'],
          'trcUrl': item['trcUrl'],
        },
      );
      result.add(LxMusicMapper.toSong(rawInfo));
    }
    return result;
  }

  String? _miguPic(Object? raw) {
    if (raw is! List) return null;
    String? fallback;
    // imgSizeType 03 通常是最大图；没有标注时取第一张。
    for (final item in raw) {
      if (item is! Map) continue;
      final url = _str(item['img']);
      if (url.isEmpty) continue;
      fallback ??= url;
      if (_str(item['imgSizeType']) == '03') return url;
    }
    return fallback;
  }

  // ---------------------------------------------------------------------------
  // 通用组装
  // ---------------------------------------------------------------------------
  Map<String, dynamic> _musicInfo({
    required String source,
    required String rawId,
    required String name,
    required String singer,
    required String albumName,
    String? albumId,
    String? picUrl,
    Object? interval,
    required String songmid,
    required List<Map<String, dynamic>> qualities,
    required Map<String, dynamic> qualityMap,
    Map<String, dynamic> extraMeta = const {},
  }) {
    return {
      'id': rawId,
      'name': name,
      'singer': singer,
      'source': source,
      'interval': interval,
      'meta': {
        'songId': songmid,
        'albumName': albumName,
        'picUrl': picUrl,
        if (albumId != null && albumId.isNotEmpty) 'albumId': albumId,
        'qualitys': qualities,
        '_qualitys': qualityMap,
        ...extraMeta,
      },
    };
  }

  Object? _first(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      if (map[key] != null) return map[key];
    }
    return null;
  }

  String _str(Object? value) {
    if (value == null) return '';
    return value.toString().trim();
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

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0';
    const units = ['B', 'K', 'M', 'G'];
    var value = bytes.toDouble();
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    return unit == 0
        ? '${value.round()}${units[unit]}'
        : '${value.toStringAsFixed(2)}${units[unit]}';
  }

  /// 网易云搜索封面：统一 HTTPS 并追加缩略图尺寸，Android 上避免明文图片被拦。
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

  String _cleanText(String value) {
    return value
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .trim();
  }
}
