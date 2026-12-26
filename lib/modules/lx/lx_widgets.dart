import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models/song.dart';
import '../../providers/lx_provider.dart';
import '../../services/lx/lx_models.dart';
import '../../services/lx/lx_music_mapper.dart';
import '../netease/netease_add_to_playlist_sheet.dart';
import 'lx_miuix_ui.dart';

Color lxSourceColor(String? source) {
  switch (source) {
    case 'kw':
      return const Color(0xFF3482FF);
    case 'kg':
      return const Color(0xFFFF8A2B);
    case 'tx':
      return const Color(0xFF20B76A);
    case 'wy':
      return const Color(0xFFE84848);
    case 'mg':
      return const Color(0xFF8B5CF6);
    case 'local':
      return const Color(0xFF7A7A7A);
    default:
      return const Color(0xFF7A7A7A);
  }
}

class LxSourceBadge extends StatelessWidget {
  final String source;
  final bool compact;

  const LxSourceBadge({super.key, required this.source, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final color = lxSourceColor(source);
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 1 : 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: mx.MiuixText(
        lxSourceLabel(source).replaceAll('音乐', ''),
        style: compact ? textStyles.footnote2 : textStyles.footnote1,
        color: color,
        fontWeight: FontWeight.w600,
        maxLines: 1,
      ),
    );
  }
}

class LxCover extends StatelessWidget {
  final String? url;
  final double size;
  final double radius;

  const LxCover({
    super.key,
    required this.url,
    this.size = 48,
    this.radius = 14,
  });

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final fallback = Container(
      width: size,
      height: size,
      color: colors.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note_rounded,
        size: size * 0.5,
        color: colors.onSurfaceContainerVariant,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null || url!.isEmpty
          ? fallback
          : CachedNetworkImage(
              imageUrl: url!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              placeholder: (_, _) => fallback,
              errorWidget: (_, _, _) => fallback,
            ),
    );
  }
}

class LxEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  const LxEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(26),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 36, color: colors.onPrimaryContainer),
            ),
            const SizedBox(height: 18),
            mx.MiuixText(
              title,
              style: textStyles.title3,
              color: colors.onBackground,
              textAlign: TextAlign.center,
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 8),
              mx.MiuixText(
                subtitle!,
                color: colors.onSurfaceSecondary,
                fontSize: 14,
                height: 1.5,
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// 选择/新建 LX 歌单并把一首歌加进去（Miuix 底部弹层）。
Future<void> showLxAddToPlaylistSheet(BuildContext context, Song song) async {
  // 网易云渠道歌曲必须写入网易云账号的在线歌单，而不是本地 LX 歌单。
  if (isNeteaseSong(song)) {
    return showNeteaseAddToPlaylistSheet(context, song);
  }
  final raw = LxMusicMapper.musicInfoOf(song);
  if (raw == null) {
    showLxMiuixMessage(context, '这首歌没有可用的在线歌曲信息，无法加入歌单');
    return;
  }
  final provider = context.read<LxProvider>();
  final playlists = provider.playlists;
  final selected = await showLxMiuixSheet<String>(
    context: context,
    builder: (sheetContext) {
      final colors = mx.MiuixTheme.of(sheetContext).colors;
      final textStyles = mx.MiuixTheme.of(sheetContext).textStyles;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 10),
            child: Row(
              children: [
                mx.MiuixText(
                  '加入歌单',
                  style: textStyles.title3,
                  color: colors.onBackground,
                ),
                const Spacer(),
                mx.MiuixText(
                  '${playlists.length} 个歌单',
                  color: colors.onSurfaceSecondary,
                  fontSize: 13,
                ),
              ],
            ),
          ),
          if (playlists.isNotEmpty)
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: playlists.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, index) {
                  final playlist = playlists[index];
                  return mx.MiuixCard(
                    cornerRadius: 18,
                    colors: mx.MiuixCardColors(
                      color: colors.surfaceContainer,
                      contentColor: colors.onSurfaceContainer,
                    ),
                    onPressed: () =>
                        Navigator.of(sheetContext).pop(playlist.id),
                    insideMargin: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.queue_music_rounded,
                          color: colors.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: mx.MiuixText(
                            playlist.name,
                            color: colors.onSurfaceContainer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        mx.MiuixText(
                          '${playlist.songCount} 首',
                          color: colors.onSurfaceContainerVariant,
                          fontSize: 12,
                        ),
                      ],
                    ),
                  );
                },
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
              child: mx.MiuixText(
                '还没有歌单，先创建一个来收藏当前歌曲。',
                color: colors.onSurfaceSecondary,
                fontSize: 14,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: SizedBox(
              width: double.infinity,
              child: mx.MiuixCard(
                cornerRadius: 18,
                colors: mx.MiuixCardColors(
                  color: colors.primary,
                  contentColor: colors.onPrimary,
                ),
                onPressed: () => Navigator.of(sheetContext).pop('__create__'),
                insideMargin: const EdgeInsets.symmetric(vertical: 14),
                child: Center(
                  child: mx.MiuixText(
                    '新建歌单并添加',
                    color: colors.onPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
  if (selected == null) return;
  if (selected == '__create__') {
    if (!context.mounted) return;
    final name = await showLxPlaylistNameDialog(context);
    if (name == null || !context.mounted) return;
    final playlist = await provider.createPlaylist(name);
    final added = await provider.addSongToPlaylist(playlist.id, raw);
    if (context.mounted) {
      showLxMiuixMessage(context, added ? '已加入「${playlist.name}」' : '这首歌已在歌单中');
    }
    return;
  }
  final playlist = provider.playlistById(selected);
  if (playlist == null) return;
  final added = await provider.addSongToPlaylist(playlist.id, raw);
  if (context.mounted) {
    showLxMiuixMessage(context, added ? '已加入「${playlist.name}」' : '这首歌已在歌单中');
  }
}

Future<String?> showLxPlaylistNameDialog(BuildContext context) async {
  final controller = TextEditingController();
  final result = await showLxMiuixDialog<String>(
    context: context,
    title: '新建歌单',
    summary: '给歌单起个名字，创建后可继续把搜索到的歌曲加入其中。',
    contentBuilder: (dialogContext) {
      return mx.MiuixTextField(
        controller: controller,
        autofocus: true,
        singleLine: true,
        label: '歌单名称',
        useLabelAsPlaceholder: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (value) {
          final v = value.trim();
          if (v.isNotEmpty) Navigator.of(dialogContext).pop(v);
        },
      );
    },
    actions: [
      Builder(
        builder: (ctx) => mx.MiuixButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: mx.MiuixText(
            '取消',
            color: mx.MiuixButtonDefaults.buttonColors(ctx).contentColor,
          ),
        ),
      ),
      Builder(
        builder: (ctx) => mx.MiuixButton(
          colors: mx.MiuixButtonDefaults.buttonColorsPrimary(ctx),
          onPressed: () {
            final value = controller.text.trim();
            if (value.isNotEmpty) Navigator.of(ctx).pop(value);
          },
          child: mx.MiuixText(
            '创建',
            color: mx.MiuixButtonDefaults.buttonColorsPrimary(ctx).contentColor,
          ),
        ),
      ),
    ],
  );
  controller.dispose();
  return result;
}
