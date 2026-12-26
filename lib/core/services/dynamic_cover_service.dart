/// 动态封面已随第三方在线接口一并移除，本兼容层只提供 UI 所需的无网络查询。
bool shouldLoadDynamicCover({
  required bool enabled,
  required bool allowOnMobile,
  required bool isWifi,
}) {
  if (!enabled) return false;
  return isWifi || allowOnMobile;
}

enum DyCoverProbe { present, absent, unknown }

String dyCoverStatusText({
  required bool isOnline,
  required String albumAudioId,
  required bool? known,
  bool probing = false,
}) {
  if (!isOnline || albumAudioId.isEmpty) return '不适用';
  if (known != null) return known ? '有' : '无';
  return probing ? '检测中…' : '未获取到';
}

/// 当前版本不再加载专辑动态封面。保留最小接口供旧页面编译。
class DynamicCoverService {
  DynamicCoverService._();
  static final DynamicCoverService instance = DynamicCoverService._();

  Future<bool> shouldLoad(Object song) async => false;

  String streamUrlFor(String albumAudioId) => '';

  Future<bool> hasDynamicCover(String albumAudioId) async => false;

  bool? lastKnownResult(String albumAudioId) => false;

  void resetSessionCache() {}
}
