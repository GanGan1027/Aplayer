import 'dart:convert';
import 'dart:io' show GZipCodec;

import 'lx_models.dart';
import 'lx_music_mapper.dart';

/// `.lxmc` 配置文件的编解码器。
///
/// LX 的 `.lxmc` 不是密码学意义上的加密，而是 `gzip(JSON)`：
/// - 写：`gzip(JSON.stringify({type:'playListPart_v2', data: ...}))`
/// - 读：gzip 解压后 `JSON.parse`，并对早期被序列化两次的 bug 做兼容。
///
/// 因此这里的输出可以原样交给兼容应用导入。
class LxPlaylistCodec {
  const LxPlaylistCodec._();

  static const String kTypeV2 = 'playListPart_v2';
  static const String kTypeV1 = 'playListPart';

  /// 解析 `.lxmc` 或未压缩的 `.json`。
  static LxPlaylist decode(List<int> bytes, {String? fileName}) {
    if (bytes.isEmpty) {
      throw const FormatException('文件为空');
    }
    final gzip = bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b;
    late String text;
    try {
      text = gzip ? utf8.decode(GZipCodec().decode(bytes)) : utf8.decode(bytes);
      if (text.isNotEmpty && text.codeUnitAt(0) == 0xFEFF) {
        text = text.substring(1);
      }
    } catch (error) {
      throw FormatException('歌单文件解压/解码失败：$error');
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(text);
      if (decoded is String) {
        // 修复 LX 在 v1.14.0 附近出现的双重序列化文件。
        decoded = jsonDecode(decoded);
      }
    } catch (error) {
      throw FormatException('歌单文件 JSON 解析失败：$error');
    }
    if (decoded is! Map) {
      throw const FormatException('不是有效的 .lxmc 歌单文件');
    }
    final root = Map<String, dynamic>.from(decoded);
    final type = (root['type'] ?? '').toString();
    final data = root['data'];
    if (data is! Map) {
      throw FormatException('歌单文件缺少 data 字段（type=$type）');
    }
    final dataMap = Map<String, dynamic>.from(data);

    if (type != kTypeV2 && type != kTypeV1) {
      throw FormatException('不支持的文件类型：$type');
    }

    final rawList = dataMap['list'];
    final musicInfos = <Map<String, dynamic>>[];
    if (rawList is List) {
      for (final item in rawList) {
        if (item is! Map) continue;
        var raw = Map<String, dynamic>.from(item);
        if (type == kTypeV1) {
          raw = LxMusicMapper.normalizeMusicInfo(raw);
        } else {
          raw = LxMusicMapper.normalizeMusicInfo(raw);
        }
        if ((raw['name'] ?? '').toString().isEmpty) continue;
        musicInfos.add(raw);
      }
    }

    final fallbackName = () {
      var name = (fileName ?? '歌单').split(RegExp(r'[/\\]')).last;
      name = name.replaceFirst(
        RegExp(r'\.(lxmc|json)$', caseSensitive: false),
        '',
      );
      return name.isEmpty ? '歌单' : name;
    }();

    var id = (dataMap['id'] ?? '').toString();
    if (id.isEmpty) id = 'lx_${DateTime.now().microsecondsSinceEpoch}';
    var name = (dataMap['name'] ?? '').toString();
    if (name.isEmpty) name = fallbackName;

    return LxPlaylist(
      id: id,
      name: name,
      source: dataMap['source']?.toString(),
      sourceListId: dataMap['sourceListId']?.toString(),
      locationUpdateTime: (dataMap['locationUpdateTime'] as num?)?.toInt(),
      musicInfos: musicInfos,
    );
  }

  /// 生成兼容的 `.lxmc` 字节（gzip 压缩的 UTF-8 JSON）。
  static List<int> encode(LxPlaylist playlist) {
    final payload = {'type': kTypeV2, 'data': playlist.toLxDataJson()};
    final text = jsonEncode(payload);
    return GZipCodec().encode(utf8.encode(text));
  }

  /// 用于调试/测试的纯 JSON 视图（不是导入 LX 的格式）。
  static Map<String, dynamic> encodeJson(LxPlaylist playlist) => {
    'type': kTypeV2,
    'data': playlist.toLxDataJson(),
  };
}
