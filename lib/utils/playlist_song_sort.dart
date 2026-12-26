import 'package:pinyin/pinyin.dart';

/// 汉字 → 无声调拼音（小写）的单字缓存。
final Map<String, String> _pinyinCharCache = {};

/// 把名称转成按拼音 A→Z 的排序键。
///
/// 用于本地曲库「按标题 / 按歌手」排序，不依赖任何在线账号。
String pinyinSortKey(String name) {
  final buffer = StringBuffer();
  for (final rune in name.runes) {
    if (rune >= 0x4E00 && rune <= 0x9FFF) {
      final char = String.fromCharCode(rune);
      buffer.write(
        _pinyinCharCache[char] ??= PinyinHelper.getPinyinE(
          char,
          separator: '',
          defPinyin: char,
          format: PinyinFormat.WITHOUT_TONE,
        ).toLowerCase(),
      );
    } else {
      buffer.write(String.fromCharCode(rune));
    }
  }
  return buffer.toString().toLowerCase();
}
