import 'dart:async';

import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';

import '../../core/animations/lucian_motion.dart';

/// Miuix 主色/次色按钮封装（可选前置图标，内容颜色与按钮状态一致）。
class LxMiuixButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool primary;
  final bool expanded;

  const LxMiuixButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.primary = false,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final baseColors = primary
        ? mx.MiuixButtonDefaults.buttonColorsPrimary(context)
        : mx.MiuixButtonDefaults.buttonColors(context);
    final contentColor = onPressed == null
        ? baseColors.disabledContentColor
        : baseColors.contentColor;
    final button = mx.MiuixButton(
      onPressed: onPressed,
      colors: baseColors,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: contentColor),
            const SizedBox(width: 6),
          ],
          mx.MiuixText(
            label,
            color: contentColor,
            fontWeight: FontWeight.w600,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Miuix 风格弹窗：在 flutter_miuix 的 MiuixCard 上承载内容。
/// 使用 showGeneralDialog 以支持从任意 context 调用（无需在树中维护 show 状态）。
Future<T?> showLxMiuixDialog<T>({
  required BuildContext context,
  required String title,
  String? summary,
  WidgetBuilder? contentBuilder,
  List<Widget>? actions,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: 'close',
    barrierColor: Colors.black.withValues(alpha: 0.35),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      final colors = mx.MiuixTheme.of(dialogContext).colors;
      final textStyles = mx.MiuixTheme.of(dialogContext).textStyles;
      return AnimatedPadding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(dialogContext).bottom,
        ),
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Material(
                  color: Colors.transparent,
                  child: mx.MiuixCard(
                    cornerRadius: 32,
                    colors: mx.MiuixCardColors(
                      color: colors.background,
                      contentColor: colors.onBackground,
                    ),
                    insideMargin: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        mx.MiuixText(
                          title,
                          style: textStyles.title3,
                          color: colors.onBackground,
                        ),
                        if (summary != null && summary.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          mx.MiuixText(
                            summary,
                            color: colors.onSurfaceSecondary,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ],
                        if (contentBuilder != null) ...[
                          const SizedBox(height: 16),
                          contentBuilder(dialogContext),
                        ],
                        if (actions != null && actions.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              for (var i = 0; i < actions.length; i++) ...[
                                if (i > 0) const SizedBox(width: 12),
                                Expanded(child: actions[i]),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Miuix 风格底部弹层。内容自己负责滚动；这里只提供圆角背景、拖拽柄与键盘避让。
Future<T?> showLxMiuixSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    elevation: 0,
    builder: (sheetContext) {
      final colors = mx.MiuixTheme.of(sheetContext).colors;
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.onSurfaceVariantSummary.withValues(
                      alpha: 0.25,
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 6),
                Flexible(child: builder(sheetContext)),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Miuix 风格轻提示（顶部/底部浮层卡片），替代系统 Toast 的观感。
void showLxMiuixMessage(
  BuildContext context,
  String message, {
  bool long = false,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (overlayContext) {
      final colors = mx.MiuixTheme.of(overlayContext).colors;
      return Positioned(
        left: 24,
        right: 24,
        bottom: 96 + MediaQuery.paddingOf(overlayContext).bottom,
        child: IgnorePointer(
          child: Center(
            child: LucianReveal(
              duration: LucianMotion.toastDuration,
              fadeDuration: LucianMotion.toastFade,
              beginOffset: const Offset(0, 1.8),
              beginScale: 0.9,
              child: Material(
                color: Colors.transparent,
                child: mx.MiuixCard(
                  cornerRadius: 22,
                  colors: mx.MiuixCardColors(
                    color: colors.onSurface.withValues(alpha: 0.92),
                    contentColor: colors.surface,
                  ),
                  insideMargin: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  child: mx.MiuixText(
                    message,
                    color: colors.surface,
                    fontSize: 14,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  overlay.insert(entry);
  Future<void>.delayed(Duration(milliseconds: long ? 3600 : 2200), () {
    if (entry.mounted) entry.remove();
  });
}
