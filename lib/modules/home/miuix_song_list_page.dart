import 'dart:async';

import 'package:material_ui/material_ui.dart'
    hide RoundedPolygon, CornerRounding;
import 'package:provider/provider.dart';

import '../../core/layout/page_layout.dart';
import '../../data/models/song.dart';
import '../../providers/player_provider.dart';
import '../../widgets/frosted_glass.dart';
import '../lx/lx_widgets.dart';

/// 底部「播放列表」页：显示当前播放队列，支持切歌、移除与清空。
///
/// 不再承载 LX 导入歌单的侧边栏、搜索入口或 LX 歌单导入提示。
class MiuixSongListPage extends StatelessWidget {
  const MiuixSongListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context
        .select<
          PlayerProvider,
          ({int revision, int currentIndex, bool playing})
        >(
          (player) => (
            revision: player.queueRevision,
            currentIndex: player.currentIndex,
            playing: player.isPlaying,
          ),
        );
    final player = context.read<PlayerProvider>();
    final songs = player.playlist;
    final colors = Theme.of(context).colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final contentWidth = ContentWidth.resolveWidth(context, screenWidth);
    final sideInset = screenWidth > contentWidth
        ? (screenWidth - contentWidth) / 2
        : 0.0;
    final bool hasPageGlass = PageGlassScope.of(context);
    final bool hasBackgroundImage =
        Theme.of(context).scaffoldBackgroundColor == Colors.transparent;
    final bool needsOwnBlur = !hasPageGlass && hasBackgroundImage;

    return Scaffold(
      appBar: AppBar(
        title: const Text('播放列表'),
        actions: [
          if (songs.isNotEmpty)
            IconButton(
              tooltip: '清空播放列表',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => _confirmClear(context),
            ),
        ],
      ),
      body: songs.isEmpty
          ? _buildEmpty(context, colors)
          : Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    16 + sideInset,
                    12,
                    16 + sideInset,
                    8,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.queue_music_rounded,
                        size: 19,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '当前播放队列 · ${songs.length} 首',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: EdgeInsets.fromLTRB(
                      16 + sideInset,
                      0,
                      16 + sideInset,
                      120,
                    ),
                    itemCount: songs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final song = songs[index];
                      return FrostedGlass(
                        borderRadius: BorderRadius.circular(18),
                        tintColor: index == state.currentIndex
                            ? colors.primaryContainer
                            : colors.surfaceContainer,
                        tintAlpha: 0.48,
                        blurRadius: needsOwnBlur ? 24 : 0,
                        child: _QueueSongTile(
                          song: song,
                          index: index,
                          isCurrent: index == state.currentIndex,
                          playing: index == state.currentIndex && state.playing,
                          onTap: () {
                            if (index == state.currentIndex) {
                              unawaited(
                                player.isPlaying
                                    ? player.pause()
                                    : player.resume(),
                              );
                            } else {
                              unawaited(player.playSongAt(index));
                            }
                          },
                          onRemove: () {
                            unawaited(player.removeFromPlaylist(index));
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildEmpty(BuildContext context, ColorScheme colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.queue_music_rounded,
              size: 72,
              color: colors.primary.withValues(alpha: 0.85),
            ),
            const SizedBox(height: 16),
            Text(
              '播放队列是空的',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              '在搜索、榜单或歌单中点击歌曲后，当前播放列表会显示在这里。',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清空播放列表？'),
        content: const Text('将停止播放并清空当前播放队列。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<PlayerProvider>().clearPlaylist();
  }
}

class _QueueSongTile extends StatelessWidget {
  const _QueueSongTile({
    required this.song,
    required this.index,
    required this.isCurrent,
    required this.playing,
    required this.onTap,
    required this.onRemove,
  });

  final Song song;
  final int index;
  final bool isCurrent;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final subtitle = [
      if (song.artist.trim().isNotEmpty) song.artist.trim(),
      if (song.album.trim().isNotEmpty) song.album.trim(),
    ].join(' · ');
    final duration = song.duration.inSeconds > 0 ? song.displayDuration : '';

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
          child: Row(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  LxCover(url: song.artworkUri, size: 52, radius: 14),
                  if (isCurrent)
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        playing
                            ? Icons.graphic_eq_rounded
                            : Icons.pause_rounded,
                        size: 14,
                        color: colors.onPrimary,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isCurrent ? colors.primary : colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle.isEmpty ? '未知歌手' : subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: isCurrent
                            ? colors.onPrimaryContainer
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (duration.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(
                  duration,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              IconButton(
                tooltip: '从播放列表移除',
                onPressed: onRemove,
                icon: Icon(
                  Icons.close_rounded,
                  size: 19,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
