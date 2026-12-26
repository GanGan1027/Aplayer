import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/lx_provider.dart';
import 'lx_miuix_ui.dart';
import 'lx_source_tutorial_page.dart';
import 'lx_sources_page.dart';

/// 设置页「音源导入」分类的内容。
///
/// 音源导入从聚合搜索页移到这里：用户从设置 → 音源导入进入，
/// 点击按钮打开自定义音源导入/管理页；使用教程作为二级入口。
class LxSourceImportPanel extends StatefulWidget {
  const LxSourceImportPanel({super.key});

  @override
  State<LxSourceImportPanel> createState() => _LxSourceImportPanelState();
}

class _LxSourceImportPanelState extends State<LxSourceImportPanel> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LxProvider>().ensureLoaded();
    });
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    final provider = context.watch<LxProvider>();
    final enabledCount = provider.sources.where((e) => e.enabled).length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Column(
        children: [
          LxMiuixButton(
            label: '导入 / 管理音源',
            icon: Icons.extension_rounded,
            primary: true,
            expanded: true,
            onPressed: () => _push(const LxSourcesPage()),
          ),
          const SizedBox(height: 12),
          _SourceMenuCard(
            icon: Icons.school_rounded,
            title: '使用教程',
            subtitle: '从导入 JS 脚本到启用平台的完整说明',
            onTap: () => _push(const LxSourceTutorialPage()),
          ),
          const SizedBox(height: 10),
          mx.MiuixCard(
            cornerRadius: 18,
            colors: mx.MiuixCardColors(
              color: colors.surfaceContainer,
              contentColor: colors.onSurfaceContainer,
            ),
            insideMargin: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 11,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: colors.onSurfaceContainerVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: mx.MiuixText(
                    '已启用 $enabledCount 个音源。音源脚本只负责解析播放地址；搜索由本应用内置的酷我/QQ/网易云/咪咕适配器完成。',
                    style: textStyles.footnote2,
                    color: colors.onSurfaceContainerVariant,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceMenuCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SourceMenuCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    return mx.MiuixCard(
      cornerRadius: 22,
      onPressed: onTap,
      colors: mx.MiuixCardColors(
        color: colors.surfaceContainer,
        contentColor: colors.onSurfaceContainer,
      ),
      insideMargin: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: colors.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                mx.MiuixText(
                  title,
                  style: textStyles.headline2,
                  color: colors.onSurfaceContainer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                mx.MiuixText(
                  subtitle,
                  style: textStyles.footnote1,
                  color: colors.onSurfaceContainerVariant,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            color: colors.onSurfaceContainerVariant,
          ),
        ],
      ),
    );
  }
}
