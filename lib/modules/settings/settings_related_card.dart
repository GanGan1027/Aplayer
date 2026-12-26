// 「猜你想找」关联卡片（Miuix 卡片 + ArrowPreference 行）。
//
// 为什么不用 ListTile：索引生成器 _tileTypes 收录 ListTile 系，卡片里的关联项
// 若用 tile 会以「分类›子页」为归属重复入库（搜「辉光强度」出现两条）。
// 这里用 MiuixArrowPreference，不进索引。
import 'package:dpad/dpad.dart';
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';

import '../../core/build_flags.dart';
import '../../core/theme/app_dimens.dart';
import 'settings_miuix.dart';
import 'settings_related.dart';

class SettingsRelatedCard extends StatelessWidget {
  const SettingsRelatedCard({
    super.key,
    required this.rows,
    required this.colorScheme,
    required this.onTap,
  });

  /// 每条：(显示标题, 说明, 目标三元组)
  final List<({String label, String reason, SettingsTarget target})> rows;

  final ColorScheme colorScheme;
  final ValueChanged<SettingsTarget> onTap;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final theme = mx.MiuixTheme.of(context);
    final visible = rows.take(4).toList(); // 单卡最多 4 行

    return SettingsMiuixCard(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
            child: Row(
              children: [
                Icon(
                  Icons.lightbulb_outlined,
                  size: 16,
                  color: theme.colors.primary,
                ),
                const Gap(AppSpacing.xs),
                mx.MiuixText(
                  '猜你想找',
                  style: theme.textStyles.body2,
                  color: theme.colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ],
            ),
          ),
          for (final row in visible) _buildRow(row),
        ],
      ),
    );
  }

  Widget _buildRow(({String label, String reason, SettingsTarget target}) row) {
    final content = mx.MiuixArrowPreference(
      title: row.label,
      summary: row.reason,
      onClick: () => onTap(row.target),
      insideMargin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    );
    return kTvBuild
        ? DpadFocusable(onSelect: () => onTap(row.target), child: content)
        : content;
  }
}
