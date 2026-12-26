import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/netease/netease_comments_service.dart';

/// 网易云歌曲评论视图。
///
/// 复用全屏播放器/评论托盘的 CommentsView 入口；LX 网易云歌曲走这个只读评论源。
/// 支持最热/最新排序和滚动加载更多；不依赖在线评论接口。
class NeteaseCommentsView extends StatefulWidget {
  final String songId;
  final ScrollController? scrollController;
  final bool isAmStyle;

  const NeteaseCommentsView({
    super.key,
    required this.songId,
    this.scrollController,
    this.isAmStyle = false,
  });

  @override
  State<NeteaseCommentsView> createState() => _NeteaseCommentsViewState();
}

class _NeteaseCommentsViewState extends State<NeteaseCommentsView> {
  static const int _pageSize = 20;

  late final ScrollController _scrollController;
  final List<NeteaseComment> _comments = [];
  final Set<String> _ids = {};
  bool _loading = true;
  bool _loadingMore = false;
  bool _sortHot = true;
  bool _hasMore = true;
  int _offset = 0;
  int _total = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController = widget.scrollController ?? ScrollController();
    _scrollController.addListener(_onScroll);
    _load(initial: true);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    if (widget.scrollController == null) _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant NeteaseCommentsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.songId != widget.songId) {
      _comments.clear();
      _ids.clear();
      _offset = 0;
      _total = 0;
      _hasMore = true;
      _loading = true;
      _loadingMore = false;
      _error = null;
      _load(initial: true);
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 220) {
      _loadMore();
    }
  }

  Future<void> _load({required bool initial}) async {
    if (!initial && (_loadingMore || !_hasMore || _loading)) return;
    if (!initial) {
      setState(() => _loadingMore = true);
    } else if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = await NeteaseCommentsService.instance.fetchComments(
        widget.songId,
        limit: _pageSize,
        offset: initial ? 0 : _offset,
      );
      if (!mounted) return;
      setState(() {
        if (initial) {
          _comments.clear();
          _ids.clear();
          _offset = 0;
        }
        final incoming = <NeteaseComment>[
          if (initial) ...page.hotComments,
          ...page.comments,
        ];
        for (final comment in incoming) {
          if (_ids.add(comment.id)) {
            _comments.add(comment);
          } else if (comment.isHot) {
            final index = _comments.indexWhere((c) => c.id == comment.id);
            if (index >= 0) {
              _comments[index] = _comments[index].copyWith(isHot: true);
            }
          }
        }
        _offset += page.comments.length;
        _total = page.total;
        _hasMore = page.hasMore;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (initial && _comments.isEmpty) {
          _error = '评论加载失败，请稍后重试';
        } else if (_comments.isEmpty) {
          _error = '评论加载失败，请稍后重试';
        }
      });
    }
  }

  Future<void> _loadMore() async {
    await _load(initial: false);
  }

  void _toggleSort() {
    setState(() => _sortHot = !_sortHot);
  }

  List<NeteaseComment> get _sortedComments {
    final list = [..._comments];
    list.sort((a, b) {
      if (_sortHot) {
        final byLikes = b.likedCount.compareTo(a.likedCount);
        return byLikes != 0 ? byLikes : b.timeMs.compareTo(a.timeMs);
      }
      return b.timeMs.compareTo(a.timeMs);
    });
    return list;
  }

  String _timeLabel(int ms) {
    if (ms <= 0) return '';
    final date = DateTime.fromMillisecondsSinceEpoch(ms);
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inHours < 1) return '${diff.inMinutes} 分钟前';
    if (diff.inDays < 1) return '${diff.inHours} 小时前';
    if (diff.inDays < 30) return '${diff.inDays} 天前';
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String _countLabel(int count) {
    if (count >= 10000) return '${(count / 10000).toStringAsFixed(1)}万';
    return '$count';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final white = widget.isAmStyle ? Colors.white : null;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Text(
                _total > 0 ? '评论 $_total' : '评论',
                style: textTheme.titleSmall?.copyWith(
                  color: white ?? cs.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _toggleSort,
                icon: Icon(
                  _sortHot ? Icons.local_fire_department : Icons.schedule,
                  size: 17,
                ),
                label: Text(_sortHot ? '最热' : '最新'),
              ),
            ],
          ),
        ),
        if (_loading && _comments.isEmpty)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_error != null && _comments.isEmpty)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.comment_outlined,
                    size: 40,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  Text(_error!, style: TextStyle(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => _load(initial: true),
                    child: const Text('重新加载'),
                  ),
                ],
              ),
            ),
          )
        else if (_comments.isEmpty)
          Expanded(
            child: Center(
              child: Text('暂无评论', style: TextStyle(color: cs.onSurfaceVariant)),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
              itemCount: _sortedComments.length + (_loadingMore ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index >= _sortedComments.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                  );
                }
                final comment = _sortedComments[index];
                return _CommentCard(
                  comment: comment,
                  timeLabel: _timeLabel(comment.timeMs),
                  countLabel: _countLabel(comment.likedCount),
                  isAmStyle: widget.isAmStyle,
                );
              },
            ),
          ),
      ],
    );
  }
}

class _CommentCard extends StatelessWidget {
  final NeteaseComment comment;
  final String timeLabel;
  final String countLabel;
  final bool isAmStyle;

  const _CommentCard({
    required this.comment,
    required this.timeLabel,
    required this.countLabel,
    required this.isAmStyle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final white = isAmStyle ? Colors.white : null;
    final secondary = isAmStyle ? Colors.white70 : cs.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: white == null
            ? cs.surfaceContainerHighest.withValues(alpha: 0.42)
            : Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Avatar(url: comment.avatarUrl, username: comment.username),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        comment.username,
                        style: textTheme.labelLarge?.copyWith(
                          color: white ?? cs.primary,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (comment.isHot)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.tertiaryContainer.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '热门',
                            style: textTheme.labelSmall?.copyWith(
                              color: cs.onTertiaryContainer,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  comment.content,
                  style: textTheme.bodyMedium?.copyWith(
                    color: white ?? cs.onSurface,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (timeLabel.isNotEmpty)
                      Text(
                        timeLabel,
                        style: textTheme.labelSmall?.copyWith(color: secondary),
                      ),
                    const Spacer(),
                    Icon(
                      Icons.favorite_border_rounded,
                      size: 15,
                      color: secondary,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      countLabel,
                      style: textTheme.labelSmall?.copyWith(color: secondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String? url;
  final String username;

  const _Avatar({this.url, required this.username});

  @override
  Widget build(BuildContext context) {
    final char = username.isEmpty ? '云' : username.characters.first;
    final fallback = CircleAvatar(
      radius: 18,
      child: Text(
        char,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    );
    if (url == null || url!.isEmpty) return fallback;
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: url!,
        width: 36,
        height: 36,
        fit: BoxFit.cover,
        placeholder: (_, _) => fallback,
        errorWidget: (_, _, _) => fallback,
      ),
    );
  }
}
