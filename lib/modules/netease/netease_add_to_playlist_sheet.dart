import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';

import '../../data/models/song.dart';
import '../../services/netease/netease_auth.dart';
import '../../services/netease/netease_content_service.dart';
import '../../services/netease/netease_song_id.dart';
import '../../widgets/frosted_glass.dart';
import '../../widgets/smart_artwork_image.dart';
import '../lx/lx_miuix_ui.dart';

// 保持旧调用方（lx_widgets / comments_view）的 import 兼容。
export '../../services/netease/netease_song_id.dart'
    show isNeteaseSong, neteaseSongIdOf;

/// 选择当前网易云账号的在线歌单，把歌曲加进去。
///
/// 搜索/播放页的「添加到歌单」在网易云歌曲上统一走这里，不再写入本地 LX 歌单。
Future<void> showNeteaseAddToPlaylistSheet(
  BuildContext context,
  Song song,
) async {
  final songId = neteaseSongIdOf(song);
  if (songId == null) {
    showLxMiuixMessage(context, '无法获取这首歌的网易云歌曲 ID', long: true);
    return;
  }
  if (!NeteaseAuth.instance.isLoggedIn) {
    showLxMiuixMessage(context, '请先登录网易云音乐后再添加到在线歌单', long: true);
    return;
  }

  final selected = await showLxMiuixSheet<NeteasePlaylistSummary>(
    context: context,
    builder: (sheetContext) => const _NeteasePlaylistPicker(),
  );
  if (selected == null) return;

  try {
    await NeteaseContentService.instance.addSongsToPlaylist(
      playlistId: selected.id,
      songIds: [songId],
    );
    if (context.mounted) {
      showLxMiuixMessage(context, '已加入网易云歌单「${selected.name}」');
    }
  } on NeteaseAuthRequiredException catch (error) {
    if (context.mounted) {
      showLxMiuixMessage(context, error.message, long: true);
    }
  } on NeteaseContentException catch (error) {
    if (context.mounted) {
      showLxMiuixMessage(context, error.message, long: true);
    }
  } catch (error) {
    if (context.mounted) {
      showLxMiuixMessage(context, '添加到网易云歌单失败：$error', long: true);
    }
  }
}

class _NeteasePlaylistPicker extends StatefulWidget {
  const _NeteasePlaylistPicker();

  @override
  State<_NeteasePlaylistPicker> createState() => _NeteasePlaylistPickerState();
}

class _NeteasePlaylistPickerState extends State<_NeteasePlaylistPicker> {
  late Future<List<NeteasePlaylistSummary>> _future;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = NeteaseContentService.instance.fetchUserPlaylists();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _retry() {
    setState(() {
      _future = NeteaseContentService.instance.fetchUserPlaylists();
    });
  }

  List<NeteasePlaylistSummary> _showLikedFirst(
    List<NeteasePlaylistSummary> playlists,
  ) {
    final result = [...playlists];
    result.sort((a, b) {
      final aLiked = a.name.contains('喜欢的音乐');
      final bLiked = b.name.contains('喜欢的音乐');
      if (aLiked != bLiked) return aLiked ? -1 : 1;
      return 0;
    });
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    return FutureBuilder<List<NeteasePlaylistSummary>>(
      future: _future,
      builder: (context, snapshot) {
        final all = (snapshot.data ?? const <NeteasePlaylistSummary>[])
            .where((playlist) => playlist.writable)
            .toList();
        final waiting =
            snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData;
        final error = snapshot.error;
        final needle = _query.trim().toLowerCase();
        final filtered = needle.isEmpty
            ? [...all]
            : all
                  .where(
                    (playlist) => playlist.name.toLowerCase().contains(needle),
                  )
                  .toList();
        final playlists = _showLikedFirst(filtered);
        final countLabel = waiting
            ? '加载中'
            : error != null
            ? '加载失败'
            : needle.isEmpty
            ? '${all.length} 个歌单'
            : '${playlists.length}/${all.length} 个歌单';

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 10),
              child: Row(
                children: [
                  mx.MiuixText(
                    '加入在线歌单',
                    style: textStyles.title3,
                    color: colors.onBackground,
                  ),
                  const Spacer(),
                  mx.MiuixText(
                    countLabel,
                    color: colors.onSurfaceSecondary,
                    fontSize: 13,
                  ),
                ],
              ),
            ),
            if (!waiting && error == null && all.length > 6)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                child: mx.MiuixTextField(
                  controller: _searchController,
                  singleLine: true,
                  label: '搜索歌单',
                  useLabelAsPlaceholder: true,
                  textInputAction: TextInputAction.search,
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
            if (waiting)
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 28, 24, 36),
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              )
            else if (error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    mx.MiuixText(
                      error is NeteaseAuthRequiredException
                          ? '请先登录网易云音乐，再选择在线歌单'
                          : '加载网易云在线歌单失败：$error',
                      color: colors.onSurfaceSecondary,
                      fontSize: 14,
                    ),
                    const SizedBox(height: 10),
                    Builder(
                      builder: (buttonContext) {
                        final buttonColors =
                            mx.MiuixButtonDefaults.buttonColorsPrimary(
                              buttonContext,
                            );
                        return mx.MiuixButton(
                          colors: buttonColors,
                          onPressed: _retry,
                          child: mx.MiuixText(
                            '重试',
                            color: buttonColors.contentColor,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              )
            else if (playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: mx.MiuixText(
                  needle.isEmpty ? '当前账号还没有可写入的网易云在线歌单。' : '没有匹配的在线歌单。',
                  color: colors.onSurfaceSecondary,
                  fontSize: 14,
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: playlists.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final playlist = playlists[index];
                    return FrostedGlass(
                      borderRadius: BorderRadius.circular(18),
                      tintColor: colors.surfaceContainer,
                      tintAlpha: 0.48,
                      // 弹层背景本身是实色，卡片不再叠第二层模糊。
                      blurRadius: 0,
                      child: mx.MiuixCard(
                        cornerRadius: 18,
                        colors: mx.MiuixCardColors(
                          color: Colors.transparent,
                          contentColor: colors.onSurfaceContainer,
                        ),
                        onPressed: () => Navigator.of(context).pop(playlist),
                        insideMargin: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            SmartArtworkImage(
                              artworkUri: playlist.coverUrl,
                              size: 44,
                              borderRadius: 10,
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
                              '${playlist.trackCount} 首',
                              color: colors.onSurfaceContainerVariant,
                              fontSize: 12,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
