import 'local_danmaku_store.dart';
import 'danmaku_entry.dart';

/// 弹幕数据源抽象。
///
/// V1 只实装 [LocalDanmakuSource]（本地持久化）。官方弹幕源实装后
/// （见计划 Task 14），在 `MvDanmakuLayer` 前组合多个 source 即可，
/// 核心算法层无需任何改动。
abstract class DanmakuSource {
  /// 加载该视频的全部弹幕。**约定：实现不得抛出异常**，失败一律返回空列表。
  Future<List<DanmakuEntry>> load();
}

/// 本地弹幕源：读取用户自己发送并持久化的弹幕。
class LocalDanmakuSource implements DanmakuSource {
  final LocalDanmakuStore store;

  /// 视频 key，形如 `mv:<videoId>` 或 `mv:<hash>`。
  final String key;

  const LocalDanmakuSource({required this.store, required this.key});

  @override
  Future<List<DanmakuEntry>> load() async {
    try {
      return await store.load(key);
    } catch (_) {
      return const [];
    }
  }
}
