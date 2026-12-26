import 'package:material_ui/material_ui.dart';

import '../../services/netease/netease_track_matcher.dart';
import 'netease_comments_view.dart';

/// 非网易/非在线 LX 歌曲的评论回退视图。
///
/// 这些平台没有在 App 内接入独立的评论接口；这里用「歌名 + 歌手」在网易云
/// 搜索同名歌曲，再用其网易云歌曲 id 展示公开评论。评论内容来自网易云，
/// 在 UI 上明确标注来源，避免误认为是原平台评论。
class NeteaseLookupCommentsView extends StatefulWidget {
  final String title;
  final String artist;
  final int durationMs;
  final ScrollController? scrollController;
  final bool isAmStyle;

  const NeteaseLookupCommentsView({
    super.key,
    required this.title,
    required this.artist,
    this.durationMs = 0,
    this.scrollController,
    this.isAmStyle = false,
  });

  @override
  State<NeteaseLookupCommentsView> createState() =>
      _NeteaseLookupCommentsViewState();
}

class _NeteaseLookupCommentsViewState extends State<NeteaseLookupCommentsView> {
  String? _songId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant NeteaseLookupCommentsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.title != widget.title ||
        oldWidget.artist != widget.artist ||
        oldWidget.durationMs != widget.durationMs) {
      _songId = null;
      _error = null;
      _loading = true;
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final query = '${widget.title} ${widget.artist}'.trim();
    if (query.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '缺少歌名或歌手，无法匹配评论';
        });
      }
      return;
    }
    try {
      final match = await NeteaseTrackMatcher.findBest(
        title: widget.title,
        artist: widget.artist,
        durationMs: widget.durationMs,
      );
      final id = match?.id;
      if (!mounted) return;
      setState(() {
        _loading = false;
        _songId = id;
        _error = id == null ? '未找到可匹配的网易云歌曲' : null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '评论匹配失败：$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('正在匹配评论…'),
          ],
        ),
      );
    }
    final songId = _songId;
    if (songId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error ?? '暂无评论',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 14, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '当前歌曲没有原平台评论接口，评论来自网易云音乐匹配',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: NeteaseCommentsView(
            songId: songId,
            scrollController: widget.scrollController,
            isAmStyle: widget.isAmStyle,
          ),
        ),
      ],
    );
  }
}
