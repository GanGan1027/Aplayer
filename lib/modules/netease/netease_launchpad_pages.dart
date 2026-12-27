import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart'
    hide RoundedPolygon, CornerRounding;
import 'package:provider/provider.dart';

import '../../core/layout/page_layout.dart';
import '../../core/playback/playback_tap.dart';
import '../../data/models/song.dart';
import '../../providers/lx_provider.dart';
import '../../providers/player_provider.dart';
import '../../services/netease/netease_auth.dart';
import '../../services/netease/netease_content_service.dart';
import '../lx/lx_miuix_ui.dart';
import '../lx/lx_search_page.dart';
import '../lx/lx_widgets.dart';
import 'netease_qr_login_page.dart';

/// 网易云歌曲列表页：用于每日推荐、我喜欢的音乐、私人 FM、歌单详情。
class NeteaseSongsPage extends StatefulWidget {
  const NeteaseSongsPage({
    super.key,
    required this.title,
    required this.loader,
    this.requiresLogin = false,
    this.emptyMessage = '暂无歌曲',
  });

  final String title;
  final Future<List<Song>> Function() loader;
  final bool requiresLogin;
  final String emptyMessage;

  @override
  State<NeteaseSongsPage> createState() => _NeteaseSongsPageState();
}

class _NeteaseSongsPageState extends State<NeteaseSongsPage> {
  List<Song> _songs = const [];
  bool _loading = true;
  bool _needsLogin = false;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    NeteaseAuth.instance.addListener(_onAuthChanged);
    _load();
  }

  @override
  void dispose() {
    NeteaseAuth.instance.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (!mounted) return;
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    if (widget.requiresLogin && !NeteaseAuth.instance.isLoggedIn) {
      setState(() {
        _songs = const [];
        _loading = false;
        _needsLogin = true;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _needsLogin = false;
      _error = null;
    });
    try {
      final songs = await widget.loader();
      if (!mounted || generation != _generation) return;
      setState(() {
        _songs = songs;
        _loading = false;
      });
    } on NeteaseAuthRequiredException {
      if (!mounted || generation != _generation) return;
      setState(() {
        _songs = const [];
        _loading = false;
        _needsLogin = true;
        _error = null;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _songs = const [];
        _loading = false;
        _error = '$error';
      });
    }
  }

  Future<void> _play(Song song, int index) async {
    final lxProvider = context.read<LxProvider>();
    final player = context.read<PlayerProvider>();
    try {
      await lxProvider.ensureLoaded();
    } catch (error) {
      if (mounted) {
        showLxMiuixMessage(context, '音源初始化失败：$error', long: true);
      }
      return;
    }
    if (!mounted) return;
    if (!lxProvider.supportsSource(song.lxSource ?? 'wy')) {
      showLxMiuixMessage(
        context,
        '未启用支持网易云的 LX 音源，请先在「设置 → 音源导入」中导入并启用支持 wy 的音源',
        long: true,
      );
      return;
    }
    showLxMiuixMessage(context, '正在解析播放：${song.title}');
    await playTappedSong(
      player: player,
      songs: _songs,
      index: index,
      canQueue: (candidate) =>
          candidate.isOnline &&
          lxProvider.supportsSource(candidate.lxSource ?? 'wy'),
    );
  }

  Future<void> _playAll() async {
    final lxProvider = context.read<LxProvider>();
    final player = context.read<PlayerProvider>();
    try {
      await lxProvider.ensureLoaded();
    } catch (error) {
      if (mounted) {
        showLxMiuixMessage(context, '音源初始化失败：$error', long: true);
      }
      return;
    }
    if (!mounted) return;
    final playable = _songs
        .where(
          (song) =>
              song.isOnline && lxProvider.supportsSource(song.lxSource ?? 'wy'),
        )
        .toList();
    if (playable.isEmpty) {
      showLxMiuixMessage(
        context,
        '当前列表没有可播放的歌曲，请先在「设置 → 音源导入」启用支持网易云(wy)的 LX 音源',
        long: true,
      );
      return;
    }
    await player.playSong(playable.first);
    if (playable.length > 1) {
      await player.insertAfterCurrent(playable.skip(1).toList());
    }
    if (mounted) showLxMiuixMessage(context, '开始播放 ${playable.length} 首歌曲');
  }

  Future<void> _openLogin() async {
    await Navigator.of(
      context,
      rootNavigator: true,
    ).push<bool>(MaterialPageRoute(builder: (_) => const NeteaseQrLoginPage()));
    if (!mounted) return;
    _load();
  }

  void _openAddSheet(Song song) {
    unawaited(showLxAddToPlaylistSheet(context, song));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ContentWidth(child: _buildBody(context, colors)),
    );
  }

  Widget _buildBody(BuildContext context, ColorScheme colors) {
    if (_needsLogin) {
      return _NeteaseStateMessage(
        icon: Icons.cloud_outlined,
        title: '登录网易云音乐',
        subtitle: '登录后可查看你的网易云账号内容',
        actionLabel: '扫码登录',
        onAction: _openLogin,
      );
    }
    if (_loading && _songs.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _songs.isEmpty) {
      return _NeteaseStateMessage(
        icon: Icons.cloud_off_outlined,
        title: '网易云内容加载失败',
        subtitle: _error!,
        actionLabel: '重试',
        onAction: _load,
      );
    }
    if (_songs.isEmpty) {
      return _NeteaseStateMessage(
        icon: Icons.music_off_outlined,
        title: widget.emptyMessage,
        subtitle: '可以稍后刷新再试',
        actionLabel: '刷新',
        onAction: _load,
      );
    }

    final supportsNetease = context.watch<LxProvider>().supportsSource('wy');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        itemCount: _songs.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _buildHeader(context, colors, supportsNetease);
          }
          final song = _songs[index - 1];
          return ListTile(
            leading: LxCover(url: song.artworkUri, size: 48, radius: 10),
            title: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                if (song.artist.isNotEmpty) song.artist,
                if (song.album.isNotEmpty) song.album,
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              tooltip: '加入歌单',
              onPressed: () => _openAddSheet(song),
              icon: const Icon(Icons.playlist_add_rounded),
            ),
            onTap: () => _play(song, index - 1),
          );
        },
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ColorScheme colors,
    bool supportsNetease,
  ) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '共 ${_songs.length} 首',
                  style: textTheme.labelLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _playAll,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('播放全部'),
              ),
            ],
          ),
          if (!supportsNetease) ...[
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '未启用支持网易云(wy)的 LX 音源。播放前请在「设置 → 音源导入」'
                '中导入并启用对应音源。',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.onSecondaryContainer,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 网易云榜单 / 推荐歌单等“封面卡片网格”页面。
class NeteasePlaylistGridPage extends StatefulWidget {
  const NeteasePlaylistGridPage({
    super.key,
    required this.title,
    required this.loader,
    this.emptyMessage = '暂无内容',
  });

  final String title;
  final Future<List<NeteasePlaylistSummary>> Function() loader;
  final String emptyMessage;

  @override
  State<NeteasePlaylistGridPage> createState() =>
      _NeteasePlaylistGridPageState();
}

class _NeteasePlaylistGridPageState extends State<NeteasePlaylistGridPage> {
  List<NeteasePlaylistSummary> _items = const [];
  bool _loading = true;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.loader();
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = const [];
        _loading = false;
        _error = '$error';
      });
    }
  }

  void _openPlaylist(NeteasePlaylistSummary playlist) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NeteaseSongsPage(
          title: playlist.name,
          loader: () =>
              NeteaseContentService.instance.fetchPlaylistSongs(playlist.id),
          emptyMessage: '该歌单暂无歌曲',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ContentWidth(child: _buildBody(context, colors)),
    );
  }

  Widget _buildBody(BuildContext context, ColorScheme colors) {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _items.isEmpty) {
      return _NeteaseStateMessage(
        icon: Icons.cloud_off_outlined,
        title: '网易云内容加载失败',
        subtitle: _error!,
        actionLabel: '重试',
        onAction: _load,
      );
    }
    if (_items.isEmpty) {
      return _NeteaseStateMessage(
        icon: Icons.music_off_outlined,
        title: widget.emptyMessage,
        subtitle: '可以稍后刷新再试',
        actionLabel: '刷新',
        onAction: _load,
      );
    }

    final width = MediaQuery.sizeOf(context).width;
    final columns = (width / 180).floor().clamp(2, 6);
    return RefreshIndicator(
      onRefresh: _load,
      child: GridView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: 16,
          crossAxisSpacing: 12,
          childAspectRatio: 0.72,
        ),
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final playlist = _items[index];
          return _NeteasePlaylistCard(
            playlist: playlist,
            onTap: () => _openPlaylist(playlist),
          );
        },
      ),
    );
  }
}

class _NeteasePlaylistCard extends StatelessWidget {
  const _NeteasePlaylistCard({required this.playlist, required this.onTap});

  final NeteasePlaylistSummary playlist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final countParts = <String>[
      if (playlist.trackCount > 0) '${playlist.trackCount} 首',
      if ((playlist.playCount ?? 0) > 0)
        '${_formatPlayCount(playlist.playCount!)} 播放',
    ];
    final fallback = Container(
      color: colors.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note_rounded,
        size: 36,
        color: colors.onSurfaceVariant,
      ),
    );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: playlist.coverUrl == null || playlist.coverUrl!.isEmpty
                  ? fallback
                  : CachedNetworkImage(
                      imageUrl: playlist.coverUrl!,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => fallback,
                      errorWidget: (_, _, _) => fallback,
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            playlist.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
          if (countParts.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              countParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NeteaseStateMessage extends StatelessWidget {
  const _NeteaseStateMessage({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final Future<void> Function() onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: colors.primary),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => unawaited(onAction()),
              icon: const Icon(Icons.login_rounded),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatPlayCount(int count) {
  if (count >= 100000000) {
    return '${(count / 100000000).toStringAsFixed(1)}亿';
  }
  if (count >= 10000) {
    return '${(count / 10000).toStringAsFixed(1)}万';
  }
  return '$count';
}

// ---------------------------------------------------------------------------
// 启动台（LaunchPad）入口包装
// ---------------------------------------------------------------------------

/// 每日推荐（登录后取账号每日推荐，未登录时回退到网易云推荐新音乐）。
class NeteaseDailySongsPage extends StatelessWidget {
  const NeteaseDailySongsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return NeteaseSongsPage(
      title: '每日推荐',
      loader: () => NeteaseContentService.instance.fetchDailySongs(),
      emptyMessage: '暂无每日推荐',
    );
  }
}

/// 我喜欢的音乐（原“收藏”Tab 的网易云版本）。
class NeteaseLikedSongsPage extends StatelessWidget {
  const NeteaseLikedSongsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return NeteaseSongsPage(
      title: '我喜欢的音乐',
      loader: () => NeteaseContentService.instance.fetchLikedSongs(),
      requiresLogin: true,
      emptyMessage: '还没有喜欢的歌曲',
    );
  }
}

/// 私人 FM。
class NeteasePersonalFmPage extends StatelessWidget {
  const NeteasePersonalFmPage({super.key});

  @override
  Widget build(BuildContext context) {
    return NeteaseSongsPage(
      title: '私人FM',
      loader: () => NeteaseContentService.instance.fetchFmSongs(),
      emptyMessage: '暂无私人 FM 歌曲',
    );
  }
}

/// 排行榜。
class NeteaseChartsPage extends StatelessWidget {
  const NeteaseChartsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return NeteasePlaylistGridPage(
      title: '排行榜',
      loader: () => NeteaseContentService.instance.fetchCharts(),
      emptyMessage: '暂无排行榜',
    );
  }
}

/// 推荐歌单（原“编辑精选”入口的网易云版本）。
class NeteaseRecommendedPlaylistsPage extends StatelessWidget {
  const NeteaseRecommendedPlaylistsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return NeteasePlaylistGridPage(
      title: '推荐歌单',
      loader: () => NeteaseContentService.instance.fetchRecommendedPlaylists(),
      emptyMessage: '暂无推荐歌单',
    );
  }
}

/// 搜索入口（聚合全平台，不再只查网易云）。
class NeteaseSearchPage extends StatelessWidget {
  const NeteaseSearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const LxSearchPage();
  }
}
