// 运行：dart run tool/lx_search_smoke.dart
// 作用：对五个平台公开搜索接口做一次真实的冒烟测试（不依赖自定义源）。
import 'dart:async';

import 'package:md3music/services/lx/lx_search_service.dart';

Future<void> main() async {
  final results = await LxSearchService.instance.searchAll('周杰伦', limit: 3);
  var failed = false;
  for (final result in results) {
    final line = StringBuffer(
      '${result.source} (${result.label}): ${result.songs.length} songs',
    );
    if (result.hasError) {
      failed = true;
      line.write(' ERROR=${result.error}');
    } else {
      final first = result.songs.firstOrNull;
      if (first == null || first.lxMusicInfo == null) {
        failed = true;
        line.write(' ERROR=no musicInfo');
      } else {
        line.write(
          ' first="${first.title}" / "${first.artist}"'
          ' id=${first.lxMusicInfo!['id']}'
          ' isLx=${first.isLx}',
        );
      }
    }
    print(line);
  }
  if (failed) {
    throw StateError('one or more platforms failed');
  }
  print('ALL_PLATFORMS_OK');
}
