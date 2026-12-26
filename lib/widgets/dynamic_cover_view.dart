import 'package:material_ui/material_ui.dart';

import '../../data/models/song.dart';

/// 兼容旧播放页的占位层：动态封面已移除，不再发起任何网络请求。
class DynamicCoverView extends StatelessWidget {
  final Song song;
  final bool enabled;

  const DynamicCoverView({
    super.key,
    required this.song,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
