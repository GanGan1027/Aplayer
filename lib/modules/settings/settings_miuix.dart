// 设置页的 Miuix 化组件层。
//
// 保留原设置逻辑与调用参数（title/subtitle 仍是 Widget、onChanged 仍是
// ValueChanged<bool>），只替换行与卡片的视觉实现：
// - 普通设置行：MiuixCard + MiuixBasicComponent
// - 开关行：MiuixCard + MiuixSwitchPreference
// - 分类入口：直接使用 MiuixArrowPreference
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';

import '../../core/utils/app_haptics.dart';

/// 取纯文本 Widget 的文本；带自定义 style 的 Text 仍走原 Widget 渲染，避免
/// 丢掉警告色等语义（如「不支持」「错误」）。
String? _plainText(Widget? widget) {
  if (widget is Text && widget.style == null) {
    return widget.data ?? widget.textSpan?.toPlainText();
  }
  return null;
}

EdgeInsetsGeometry _rowInsideMargin(
  bool? dense,
  EdgeInsetsGeometry? contentPadding,
) {
  if (contentPadding != null) return contentPadding;
  if (dense == true) {
    return const EdgeInsets.symmetric(horizontal: 16, vertical: 8);
  }
  return mx.MiuixBasicComponentDefaults.insideMargin;
}

/// 单个设置行的 Miuix 卡片外壳。
class SettingsMiuixCard extends StatelessWidget {
  const SettingsMiuixCard({
    super.key,
    required this.child,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
  });

  final Widget child;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: mx.MiuixCard(
        cornerRadius: 18,
        insideMargin: EdgeInsets.zero,
        child: child,
      ),
    );
  }
}

/// 开关设置行的 Miuix 版本，保持原 `AppSwitchTile` 的构造参数。
class SettingsMiuixSwitchTile extends StatelessWidget {
  const SettingsMiuixSwitchTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    this.onChanged,
    this.secondary,
    this.adaptive = false,
    this.dense,
    this.contentPadding,
  });

  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? secondary;
  final bool adaptive;
  final bool? dense;
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context) {
    final ValueChanged<bool>? changed = onChanged == null
        ? null
        : (v) {
            AppHaptics.lightImpact(HapticCategory.control);
            onChanged!(v);
          };
    final enabled = changed != null;
    final insideMargin = _rowInsideMargin(dense, contentPadding);
    final titleText = _plainText(title);
    final subtitleText = _plainText(subtitle);
    final canUsePreference =
        titleText != null && (subtitle == null || subtitleText != null);

    final Widget row;
    if (canUsePreference) {
      row = mx.MiuixSwitchPreference(
        title: titleText,
        summary: subtitleText,
        value: value,
        onChanged: changed ?? (_) {},
        enabled: enabled,
        startAction: secondary,
        insideMargin: insideMargin,
      );
    } else {
      final content = <Widget>[
        title,
        if (subtitle != null) ...[const SizedBox(height: 2), subtitle!],
      ];
      row = mx.MiuixBasicComponent(
        content: content,
        startAction: secondary,
        endActions: [
          mx.MiuixSwitch(value: value, onChanged: changed, enabled: enabled),
        ],
        insideMargin: insideMargin,
        enabled: enabled,
        onClick: changed == null ? null : () => changed(!value),
      );
    }
    return SettingsMiuixCard(child: row);
  }
}

/// 普通设置行的 Miuix 版本，兼容设置页原有 Material `ListTile` 参数。
///
/// 仅使用 MiuixBasicComponent 的布局/按压语义；title/subtitle 为普通 Text 时
/// 交给 Miuix 原生 title/summary 排版，其余情况保留原 Widget。
class SettingsMiuixListTile extends StatelessWidget {
  const SettingsMiuixListTile({
    super.key,
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.enabled = true,
    this.selected = false,
    this.contentPadding,
    this.dense,
    this.shape,
    this.tileColor,
    this.selectedTileColor,
    this.selectedColor,
    this.iconColor,
    this.textColor,
    this.focusColor,
    this.hoverColor,
    this.splashColor,
    this.visualDensity,
    this.minLeadingWidth,
    this.minVerticalPadding,
    this.horizontalTitleGap,
    this.isThreeLine,
    this.titleAlignment,
    this.enableFeedback,
  });

  final Widget? leading;
  final Widget? title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enabled;
  final bool selected;
  final EdgeInsetsGeometry? contentPadding;
  final bool? dense;
  final Object? shape;
  final Object? tileColor;
  final Object? selectedTileColor;
  final Object? selectedColor;
  final Object? iconColor;
  final Object? textColor;
  final Object? focusColor;
  final Object? hoverColor;
  final Object? splashColor;
  final Object? visualDensity;
  final Object? minLeadingWidth;
  final Object? minVerticalPadding;
  final Object? horizontalTitleGap;
  final Object? isThreeLine;
  final Object? titleAlignment;
  final Object? enableFeedback;

  @override
  Widget build(BuildContext context) {
    final insideMargin = _rowInsideMargin(dense, contentPadding);
    final titleText = _plainText(title);
    final subtitleText = _plainText(subtitle);
    final canUseBasicText =
        titleText != null && (subtitle == null || subtitleText != null);
    final titleColors = selected
        ? mx.MiuixBasicComponentColors(
            color: mx.MiuixTheme.of(context).colors.primary,
            disabledColor: mx.MiuixTheme.of(
              context,
            ).colors.disabledOnSecondaryVariant,
          )
        : null;

    final Widget row;
    if (canUseBasicText) {
      row = mx.MiuixBasicComponent(
        title: titleText,
        summary: subtitleText,
        titleColor: titleColors,
        startAction: leading,
        endActions: trailing == null ? null : [trailing!],
        insideMargin: insideMargin,
        enabled: enabled,
        onClick: enabled ? onTap : null,
      );
    } else {
      final content = <Widget>[
        if (title != null) title!,
        if (subtitle != null) ...[const SizedBox(height: 2), subtitle!],
      ];
      row = mx.MiuixBasicComponent(
        content: content.isEmpty ? const [SizedBox.shrink()] : content,
        startAction: leading,
        endActions: trailing == null ? null : [trailing!],
        insideMargin: insideMargin,
        enabled: enabled,
        onClick: enabled ? onTap : null,
      );
    }
    return SettingsMiuixCard(child: row);
  }
}
