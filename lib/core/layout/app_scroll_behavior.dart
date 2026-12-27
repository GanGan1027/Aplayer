import 'package:material_ui/material_ui.dart';

/// 应用统一滚动行为。
///
/// Android Material 3 默认使用 [StretchingOverscrollIndicator]，会对滚动内容
/// 应用拉伸 shader。页面里大量半透明的磨砂卡片经过该 shader 后，alpha 会被
/// 重新混合，拖动回弹时看起来像卡片透明度在闪。这里关闭拉伸越界指示器，
/// 保留正常滚动物理与内容布局。
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
