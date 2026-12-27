import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

/// 磨砂玻璃面：在背景之上做模糊并叠一层主题 surface 的薄 tint。
///
/// 用于开启背景图时的主界面标签页，以及 LaunchPad 卡片。
/// 只负责“玻璃层”，下面的页面/卡片必须自身透明，才能透出被模糊的背景。
class FrostedGlass extends StatelessWidget {
  const FrostedGlass({
    super.key,
    required this.child,
    this.blurRadius = 24.0,
    this.tintAlpha = 0.40,
    this.tintColor,
    this.borderRadius,
  });

  final Widget child;
  final double blurRadius;
  final double tintAlpha;

  /// 叠加色；null = 主题 surface。卡片可用表面容器色，在无背景图时仍可辨。
  final Color? tintColor;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = tintColor ?? cs.surface;
    Widget glass = BackdropFilter(
      filter: ImageFilter.blur(sigmaX: blurRadius, sigmaY: blurRadius),
      child: ColoredBox(
        color: base.withValues(alpha: tintAlpha),
        child: child,
      ),
    );
    if (borderRadius != null) {
      glass = ClipRRect(borderRadius: borderRadius!, child: glass);
    } else {
      glass = ClipRect(child: glass);
    }
    return glass;
  }
}
