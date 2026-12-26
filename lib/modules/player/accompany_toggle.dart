import 'package:material_ui/material_ui.dart';

/// 伴唱按钮已移除（在线伴奏匹配依赖已删除的第三方曲库，端侧分离保留在其他入口）。
/// 保留兼容函数让旧播放页的布局调用不再显示任何按钮。
Widget buildAccompanyToggle({
  required BuildContext context,
  required bool amStyle,
  required bool zenMode,
}) => const SizedBox.shrink();
