import 'package:file_selector/file_selector.dart';
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/lx_provider.dart';
import 'lx_miuix_ui.dart';
import 'lx_playlists_page.dart';
import 'lx_search_page.dart';

/// 设置页「LX歌单导入」分类里的 Miuix 风格入口面板。
///
/// 自定义音源与歌单导入集中在这里：歌单导入直接在本面板执行，
/// 底部「歌曲列表」只负责浏览与切换已导入歌单。
class LxHubPanel extends StatefulWidget {
  const LxHubPanel({super.key});

  @override
  State<LxHubPanel> createState() => _LxHubPanelState();
}

class _LxHubPanelState extends State<LxHubPanel> {
  bool _importing = false;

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

  Future<void> _importPlaylist() async {
    if (_importing) return;
    final provider = context.read<LxProvider>();
    final file = await openFile();
    if (file == null || !mounted) return;
    setState(() => _importing = true);
    try {
      final bytes = await file.readAsBytes();
      final playlist = await provider.importLxmc(bytes, fileName: file.name);
      if (mounted) {
        showLxMiuixMessage(
          context,
          '已导入「${playlist.name}」：${playlist.songCount} 首歌曲',
        );
      }
    } catch (error) {
      if (mounted) {
        showLxMiuixMessage(context, '导入失败：$error', long: true);
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    final provider = context.watch<LxProvider>();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Column(
        children: [
          LxMiuixButton(
            label: _importing ? '正在导入歌单…' : 'LX歌单导入（.lxmc / .json）',
            icon: Icons.file_download_outlined,
            primary: true,
            expanded: true,
            onPressed: _importing ? null : _importPlaylist,
          ),
          const SizedBox(height: 12),
          _EntryCard(
            icon: Icons.hub_rounded,
            title: '多平台聚合搜索',
            subtitle: '酷我 / QQ / 网易云 / 咪咕，一次搜索',
            trailing: '5 平台',
            onTap: () => _push(const LxSearchPage()),
          ),
          const SizedBox(height: 10),
          _EntryCard(
            icon: Icons.queue_music_rounded,
            title: '歌单管理',
            subtitle: '导出到下载目录、分享与删除已导入歌单',
            trailing: '${provider.playlists.length} 个',
            onTap: () => _push(const LxPlaylistsPage()),
          ),
          const SizedBox(height: 12),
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
                    'LX歌单导入集中在设置：导入歌单后，可在底部「播放列表」用左上角侧边栏按钮切换歌单，也可在底部「歌单列表」查看全部歌单。自定义音源已移至「设置 → 音源导入」；.lxmc 是 gzip 压缩的 JSON（非密码学加密）。',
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

class _EntryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String trailing;
  final VoidCallback onTap;

  const _EntryCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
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
          mx.MiuixText(
            trailing,
            style: textStyles.footnote1,
            color: colors.onSurfaceContainerVariant,
          ),
          const SizedBox(width: 2),
          Icon(
            Icons.chevron_right_rounded,
            color: colors.onSurfaceContainerVariant,
          ),
        ],
      ),
    );
  }
}
