import 'dart:async';

import 'package:md3music/services/netease/netease_lyrics_service.dart';

/// Flutter test 全局配置：不发起真实网易云网络请求。
///
/// 完整播放器组件测试会走到歌词取词；生产默认让网易云接口优先，但测试
/// 的 FakeAsync 环境里真实 HTTP 会留下超时/重试定时器，导致“A Timer is
/// still pending”失败。这里只关闭自动取词开关，测试本身仍可显式调用服务。
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  NeteaseLyricsService.autoFetchEnabled = false;
  await testMain();
}
