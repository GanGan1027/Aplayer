import '../../data/models/song.dart';

/// MusicInfo（v2 `meta` 结构）与 App 内 [Song] 的双向映射。
class LxMusicMapper {
  const LxMusicMapper._();

  static Duration parseInterval(Object? interval) {
    if (interval == null) return Duration.zero;
    if (interval is num) {
      return Duration(seconds: interval.round());
    }
    final text = interval.toString().trim();
    if (text.isEmpty) return Duration.zero;
    final parts = text.split(':').map((e) => int.tryParse(e) ?? 0).toList();
    if (parts.isEmpty) return Duration.zero;
    var seconds = 0;
    for (final part in parts) {
      seconds = seconds * 60 + part;
    }
    return Duration(seconds: seconds);
  }

  static String formatInterval(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (duration.inHours > 0) {
      return '${duration.inHours}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  /// 规范化 MusicInfo，让 v1 旧字段也能转成 v2 `meta` 结构。
  static Map<String, dynamic> normalizeMusicInfo(Map<String, dynamic> raw) {
    var info = Map<String, dynamic>.from(raw);
    if (info['name'] == null ||
        info['source'] == null ||
        info['meta'] is! Map) {
      info = _toNewMusicInfo(info);
    }

    final source = (info['source'] ?? '').toString();
    final meta = Map<String, dynamic>.from(info['meta'] as Map);
    if (source == 'local') {
      meta['filePath'] ??= meta['songId']?.toString() ?? '';
      meta['ext'] ??= _extensionOf(meta['filePath']?.toString() ?? '');
    } else {
      final qualitys = <Map<String, dynamic>>[];
      final rawQualitys = meta['qualitys'];
      if (rawQualitys is List) {
        for (final item in rawQualitys) {
          if (item is Map && item['type'] != null) {
            qualitys.add({
              'type': item['type'].toString(),
              if (item['size'] != null) 'size': item['size'],
              if (item['hash'] != null) 'hash': item['hash'],
            });
          }
        }
      }
      final qualityMap = <String, dynamic>{};
      final rawQualityMap = meta['_qualitys'];
      if (rawQualityMap is Map) {
        rawQualityMap.forEach((key, value) {
          if (value is Map) {
            qualityMap[key.toString()] = Map<String, dynamic>.from(value);
          }
        });
      }
      for (final q in qualitys) {
        qualityMap.putIfAbsent(q['type'].toString(), () => {'size': q['size']});
      }
      if (qualitys.isEmpty) {
        for (final entry in qualityMap.entries) {
          qualitys.add({
            'type': entry.key,
            'size': entry.value is Map ? entry.value['size'] : null,
          });
        }
      }
      // 与兼容格式相同的旧字段迁移：flac32bit -> flac24bit。
      if (qualityMap.containsKey('flac32bit') &&
          !qualityMap.containsKey('flac24bit')) {
        qualityMap['flac24bit'] = qualityMap.remove('flac32bit');
        for (var i = 0; i < qualitys.length; i++) {
          if (qualitys[i]['type'] == 'flac32bit') {
            qualitys[i]['type'] = 'flac24bit';
          }
        }
      }
      if (qualitys.isEmpty) {
        for (final type in const ['128k', '320k', 'flac', 'flac24bit']) {
          qualitys.add({'type': type, 'size': null});
          qualityMap[type] = {'size': null};
        }
      }
      meta['qualitys'] = qualitys;
      meta['_qualitys'] = qualityMap;
      meta['picUrl'] ??= info['img'];
    }
    info['meta'] = meta;
    info['id'] ??=
        '${source}_${(info['singer'] ?? '')}_${(info['name'] ?? '')}';
    info['name'] ??= '';
    info['singer'] ??= '';
    return info;
  }

  static Map<String, dynamic> _toNewMusicInfo(Map<String, dynamic> old) {
    final source = (old['source'] ?? '').toString();
    final songmid = old['songmid'] ?? old['songId'] ?? '';
    final meta = <String, dynamic>{
      'songId': songmid,
      'albumName': old['albumName'] ?? '',
      'picUrl': old['img'] ?? old['picUrl'],
      'albumId': old['albumId'],
    };
    var id = '${source}_$songmid';
    if (source == 'local') {
      meta['filePath'] = old['filePath'] ?? songmid.toString();
      meta['ext'] = old['ext'] ?? _extensionOf(meta['filePath'].toString());
    } else {
      meta['qualitys'] = old['types'] ?? const [];
      meta['_qualitys'] = old['_types'] ?? const {};
      if (source == 'tx') {
        meta['strMediaMid'] = old['strMediaMid'];
        meta['id'] = old['songId'];
        meta['albumMid'] = old['albumMid'];
      } else if (source == 'mg') {
        meta['copyrightId'] = old['copyrightId'];
        meta['lrcUrl'] = old['lrcUrl'];
        meta['mrcUrl'] = old['mrcUrl'];
        meta['trcUrl'] = old['trcUrl'];
      }
    }
    return {
      'id': id,
      'name': old['name'] ?? '',
      'singer': old['singer'] ?? '',
      'source': source,
      'interval': old['interval'],
      'meta': meta,
    };
  }

  static String _extensionOf(String path) {
    final match = RegExp(r'\.([A-Za-z0-9]+)$').firstMatch(path);
    return match?.group(1) ?? '';
  }

  /// 把一条 LX infra 转为可直接加入播放队列的 [Song]。
  static Song toSong(Map<String, dynamic> raw) {
    final info = normalizeMusicInfo(raw);
    final source = (info['source'] ?? '').toString();
    final meta = Map<String, dynamic>.from(info['meta'] as Map);
    final title = (info['name'] ?? '').toString();
    final artist = (info['singer'] ?? '').toString();
    final album = (meta['albumName'] ?? '').toString();
    final artwork = (meta['picUrl'] ?? '').toString();
    final duration = parseInterval(info['interval']);
    final rawId = (info['id'] ?? '').toString();
    final appId = rawId.isEmpty
        ? 'lx_${source}_${title.hashCode}_${artist.hashCode}'
        : 'lx_${source}_$rawId';
    final isOnline = source != 'local';
    return Song(
      id: appId,
      title: title,
      artist: artist,
      album: album,
      duration: duration,
      artworkUri: artwork.isEmpty ? null : artwork,
      isOnline: isOnline,
      localPath: isOnline ? null : (meta['filePath'] ?? '').toString(),
      quality: _highestQuality(meta),
      lxSource: source,
      lxMusicInfo: info,
    );
  }

  static String? _highestQuality(Map<String, dynamic> meta) {
    final raw = meta['_qualitys'];
    if (raw is! Map) return null;
    for (final q in const ['flac24bit', 'flac', '320k', '128k']) {
      if (raw.containsKey(q)) return q;
    }
    return null;
  }

  static Map<String, dynamic>? musicInfoOf(Song song) {
    final info = song.lxMusicInfo;
    if (info == null) return null;
    return normalizeMusicInfo(info);
  }
}
