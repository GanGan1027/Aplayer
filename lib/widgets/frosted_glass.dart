import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../core/glass/frosted_glass_opacity.dart';

/// 标记当前页面已经有整页磨砂层。
///
/// 页面已有整页模糊时，页面内的卡片只需要半透明底色，不再各自套
/// `BackdropFilter`；嵌套模糊在滚动时容易出现闪烁，而且开销更大。
class PageGlassScope extends InheritedWidget {
  const PageGlassScope({
    super.key,
    required this.enabled,
    required super.child,
  });

  final bool enabled;

  static bool of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PageGlassScope>();
    return scope?.enabled ?? false;
  }

  @override
  bool updateShouldNotify(PageGlassScope oldWidget) =>
      enabled != oldWidget.enabled;
}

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
    return ValueListenableBuilder<double>(
      valueListenable: FrostedGlassOpacity.instance,
      builder: (context, opacityScale, _) {
        final cs = Theme.of(context).colorScheme;
        final base = tintColor ?? cs.surface;
        final double effectiveTintAlpha = (tintAlpha * opacityScale)
            .clamp(0.0, 1.0)
            .toDouble();
        Widget glass = ColoredBox(
          color: base.withValues(alpha: effectiveTintAlpha),
          child: child,
        );
        if (blurRadius > 0) {
          glass = BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blurRadius, sigmaY: blurRadius),
            child: glass,
          );
        }
        if (borderRadius != null) {
          glass = ClipRRect(borderRadius: borderRadius!, child: glass);
        } else {
          glass = ClipRect(child: glass);
        }
        if (blurRadius > 0) {
          // BackdropFilter 单独成层，避免滚动时整页重绘造成玻璃闪一下。
          glass = RepaintBoundary(child: glass);
        }
        return glass;
      },
    );
  }
}
