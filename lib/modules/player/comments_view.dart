import 'package:material_ui/material_ui.dart';

import '../../data/models/song.dart';
import '../netease/netease_add_to_playlist_sheet.dart';
import 'netease_comments_view.dart';
import 'netease_lookup_comments_view.dart';
import 'widgets/player_content_bottom_fade.dart';

/// 统一评论面板入口。
///
/// 网易云歌曲直接读取网易云评论；其他 LX / 本地歌曲按歌曲名与歌手匹配一条
/// 网易云歌曲后展示公开评论。评论只读，不再提供第三方账号评论写入能力。
void showSongCommentsSheet(BuildContext context, Song song) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '评论: ${song.displayName}',
                    style: Theme.of(sheetContext).textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: CommentsView(songHash: song.id, song: song),
          ),
        ],
      ),
    ),
  );
}

/// 播放器评论 tab 与评论托盘共用的评论列表。
///
/// 本类只负责选择网易云评论数据源，不再维护任何第三方评论会话状态。
class CommentsView extends StatelessWidget {
  final String songHash;
  final String? albumAudioId;
  final String? artworkUri;
  final Song? song;
  final bool isAmStyle;
  final ScrollController? scrollController;
  final bool showComposer;

  /// 旧评论输入入口的兼容参数；只读评论视图中不再使用。
  final dynamic onReplyComment;

  const CommentsView({
    super.key,
    required this.songHash,
    this.albumAudioId,
    this.artworkUri,
    this.song,
    this.isAmStyle = false,
    this.scrollController,
    this.showComposer = true,
    this.onReplyComment,
  });

  @override
  Widget build(BuildContext context) {
    final currentSong = song;
    final Widget content;
    if (currentSong == null) {
      content = const Center(child: Text('暂无评论'));
    } else {
      final neteaseId = neteaseSongIdOf(currentSong);
      if (neteaseId != null) {
        content = NeteaseCommentsView(
          songId: neteaseId,
          scrollController: scrollController,
          isAmStyle: isAmStyle,
        );
      } else {
        content = NeteaseLookupCommentsView(
          title: currentSong.displayName,
          artist: currentSong.artist,
          durationMs: currentSong.duration.inMilliseconds,
          scrollController: scrollController,
          isAmStyle: isAmStyle,
        );
      }
    }
    // 播放器评论 tab 与歌词使用同一条底部渐隐；带输入框的评论托盘保持原样。
    return showComposer ? content : PlayerContentBottomFade(child: content);
  }
}
