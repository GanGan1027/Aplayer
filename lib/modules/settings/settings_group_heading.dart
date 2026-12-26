import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';

/// 设置分类与详情页共用的 Miuix 分组标题。
class SettingsGroupHeading extends StatelessWidget {
  const SettingsGroupHeading(this.title, {super.key, this.first = false});

  final String title;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: first ? 6 : 14, bottom: 2),
      child: mx.MiuixSmallTitle(
        title,
        insideMargin: const EdgeInsets.fromLTRB(28, 8, 28, 8),
      ),
    );
  }
}

/// 分区内的子组标签：层级低于 [SettingsGroupHeading]、高于普通设置行。
class SettingsSubGroupLabel extends StatelessWidget {
  const SettingsSubGroupLabel(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = mx.MiuixTheme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
      child: mx.MiuixText(
        title,
        style: theme.textStyles.title3,
        color: theme.colors.onBackgroundVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
