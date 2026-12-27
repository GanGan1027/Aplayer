import 'dart:async';

import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/layout/page_layout.dart';
import '../../core/playback/playback_tap.dart';
import '../../data/models/song.dart';
import '../../providers/lx_provider.dart';
import '../../providers/player_provider.dart';
import '../../services/lx/lx_models.dart';
import '../../services/lx/lx_music_mapper.dart';
import '../../services/netease/netease_auth.dart';
import '../../services/netease/netease_content_service.dart';
import '../../widgets/frosted_glass.dart';
import 'lx_miuix_ui.dart';
import 'lx_widgets.dart';
import '../netease/netease_launchpad_pages.dart';
import '../netease/netease_qr_login_page.dart';

enum _PlaylistAction { save, share, delete }

enum _SongAction { play, playNext, addToPlaylist, remove }

enum _PlaylistSource { online, local }

/// LX 歌单列表：支持 `.lxmc` 导入、导出到下载目录、分享（Miuix 风格）。
class LxPlaylistsPage extends StatefulWidget {
  const LxPlaylistsPage({super.key, this.embedded = false});

  /// Tab 内嵌形态：不显示返回键、标题为「歌单列表」。
  final bool embedded;

  @override
  State<LxPlaylistsPage> createState() => _LxPlaylistsPageState();
}

class _LxPlaylistsPageState extends State<LxPlaylistsPage> {
  _PlaylistSource _source = _PlaylistSource.online;
  List<NeteasePlaylistSummary> _onlinePlaylists = const [];
  bool _onlineLoading = true;
  bool _onlineNeedsLogin = false;
  String? _onlineError;
  int _onlineGeneration = 0;

  @override
  void initState() {
    super.initState();
    NeteaseAuth.instance.addListener(_onNeteaseAuthChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<LxProvider>().ensureLoaded();
      _loadOnlinePlaylists();
    });
  }

  @override
  void dispose() {
    NeteaseAuth.instance.removeListener(_onNeteaseAuthChanged);
    super.dispose();
  }

  void _onNeteaseAuthChanged() {
    if (!mounted) return;
    if (_source == _PlaylistSource.online) {
      _loadOnlinePlaylists();
    }
  }

  Future<void> _loadOnlinePlaylists() async {
    final generation = ++_onlineGeneration;
    if (!NeteaseAuth.instance.isLoggedIn) {
      if (!mounted) return;
      setState(() {
        _onlinePlaylists = const [];
        _onlineLoading = false;
        _onlineNeedsLogin = true;
        _onlineError = null;
      });
      return;
    }
    setState(() {
      _onlineLoading = true;
      _onlineNeedsLogin = false;
      _onlineError = null;
    });
    try {
      final playlists = await NeteaseContentService.instance
          .fetchUserPlaylists();
      if (!mounted || generation != _onlineGeneration) return;
      setState(() {
        _onlinePlaylists = playlists;
        _onlineLoading = false;
      });
    } on NeteaseAuthRequiredException {
      if (!mounted || generation != _onlineGeneration) return;
      setState(() {
        _onlinePlaylists = const [];
        _onlineLoading = false;
        _onlineNeedsLogin = true;
        _onlineError = null;
      });
    } catch (error) {
      if (!mounted || generation != _onlineGeneration) return;
      setState(() {
        _onlinePlaylists = const [];
        _onlineLoading = false;
        _onlineError = '$error';
      });
    }
  }

  void _switchSource(_PlaylistSource source) {
    if (_source == source) return;
    setState(() => _source = source);
    if (source == _PlaylistSource.online) {
      _loadOnlinePlaylists();
    }
  }

  Future<void> _openOnlineLogin() async {
    await Navigator.of(
      context,
      rootNavigator: true,
    ).push<bool>(MaterialPageRoute(builder: (_) => const NeteaseQrLoginPage()));
    if (!mounted) return;
    _loadOnlinePlaylists();
  }

  void _openOnlinePlaylist(NeteasePlaylistSummary playlist) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NeteaseSongsPage(
          title: playlist.name,
          loader: () =>
              NeteaseContentService.instance.fetchPlaylistSongs(playlist.id),
          requiresLogin: true,
          emptyMessage: '该歌单暂无歌曲',
        ),
      ),
    );
  }

  Widget _buildSourceSwitch() {
    return SegmentedButton<_PlaylistSource>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: _PlaylistSource.online, label: Text('在线歌单')),
        ButtonSegment(value: _PlaylistSource.local, label: Text('本地歌单')),
      ],
      selected: {_source},
      onSelectionChanged: (selection) {
        if (selection.isNotEmpty) _switchSource(selection.first);
      },
    );
  }

  Widget _buildOnlineContent(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    if (_onlineNeedsLogin || !NeteaseAuth.instance.isLoggedIn) {
      return LxEmptyState(
        icon: Icons.cloud_outlined,
        title: '登录网易云音乐',
        subtitle: '登录后可查看你的网易云在线歌单（喜欢的音乐、创建与收藏的歌单）',
        action: LxMiuixButton(
          label: '扫码登录',
          icon: Icons.login_rounded,
          primary: true,
          onPressed: _openOnlineLogin,
        ),
      );
    }
    if (_onlineLoading && _onlinePlaylists.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_onlineError != null && _onlinePlaylists.isEmpty) {
      return LxEmptyState(
        icon: Icons.cloud_off_outlined,
        title: '网易云歌单加载失败',
        subtitle: _onlineError!,
        action: LxMiuixButton(
          label: '重试',
          icon: Icons.refresh_rounded,
          primary: true,
          onPressed: _loadOnlinePlaylists,
        ),
      );
    }
    if (_onlinePlaylists.isEmpty) {
      return LxEmptyState(
        icon: Icons.queue_music_rounded,
        title: '还没有在线歌单',
        subtitle: '请先在网易云音乐中创建或收藏歌单，然后回来刷新。',
        action: LxMiuixButton(
          label: '刷新',
          icon: Icons.refresh_rounded,
          primary: true,
          onPressed: _loadOnlinePlaylists,
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadOnlinePlaylists,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
        children: [
          for (final playlist in _onlinePlaylists)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _LxGlassCard(
                cornerRadius: 24,
                onPressed: () => _openOnlinePlaylist(playlist),
                insideMargin: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                child: Row(
                  children: [
                    LxCover(url: playlist.coverUrl, size: 52, radius: 16),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          mx.MiuixText(
                            playlist.name,
                            style: textStyles.headline2,
                            color: colors.onSurfaceContainer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          mx.MiuixText(
                            _onlinePlaylistSubtitle(playlist),
                            style: textStyles.footnote1,
                            color: colors.onSurfaceContainerVariant,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: colors.onSurfaceContainerVariant,
                    ),
                    const SizedBox(width: 6),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _onlinePlaylistSubtitle(NeteasePlaylistSummary playlist) {
    final parts = <String>[
      if (playlist.trackCount > 0) '${playlist.trackCount} 首歌曲',
      if ((playlist.playCount ?? 0) > 0)
        '${_formatPlayCount(playlist.playCount!)} 播放',
    ];
    return parts.isEmpty ? '网易云歌单' : parts.join(' · ');
  }

  Future<void> _create() async {
    final provider = context.read<LxProvider>();
    if (!mounted) return;
    final name = await showLxPlaylistNameDialog(context);
    if (name == null || !mounted) return;
    final playlist = await provider.createPlaylist(name);
    if (!mounted) return;
    showLxMiuixMessage(context, '已创建「${playlist.name}」');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LxPlaylistDetailPage(playlistId: playlist.id),
      ),
    );
  }

  Future<void> _save(LxPlaylist playlist) async {
    final provider = context.read<LxProvider>();
    try {
      await provider.savePlaylistToDownloads(playlist);
      if (!mounted) return;
      showLxMiuixMessage(
        context,
        '已保存：${provider.playlistFileName(playlist)}',
        long: true,
      );
    } catch (error) {
      if (mounted) showLxMiuixMessage(context, '保存失败：$error', long: true);
    }
  }

  Future<void> _share(LxPlaylist playlist) async {
    final provider = context.read<LxProvider>();
    try {
      await provider.sharePlaylist(playlist);
    } catch (error) {
      if (mounted) showLxMiuixMessage(context, '分享失败：$error', long: true);
    }
  }

  Future<void> _delete(LxPlaylist playlist) async {
    final provider = context.read<LxProvider>();
    final confirmed = await showLxMiuixDialog<bool>(
      context: context,
      title: '删除歌单？',
      summary:
          '将删除本机保存的「${playlist.name}」及其 ${playlist.songCount} 首歌曲记录，不影响已导出的文件。',
      actions: [
        Builder(
          builder: (ctx) => mx.MiuixButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: mx.MiuixText(
              '取消',
              color: mx.MiuixButtonDefaults.buttonColors(ctx).contentColor,
            ),
          ),
        ),
        Builder(
          builder: (ctx) => mx.MiuixButton(
            colors: mx.MiuixButtonDefaults.buttonColorsPrimary(ctx),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: mx.MiuixText(
              '删除',
              color: mx.MiuixButtonDefaults.buttonColorsPrimary(
                ctx,
              ).contentColor,
            ),
          ),
        ),
      ],
    );
    if (confirmed != true) return;
    await provider.deletePlaylist(playlist.id);
    if (mounted) showLxMiuixMessage(context, '已删除歌单：${playlist.name}');
  }

  Future<void> _openActions(LxPlaylist playlist) async {
    final action = await showLxMiuixSheet<_PlaylistAction>(
      context: context,
      builder: (sheetContext) {
        final colors = mx.MiuixTheme.of(sheetContext).colors;
        final textStyles = mx.MiuixTheme.of(sheetContext).textStyles;
        Widget row(
          IconData icon,
          String label,
          _PlaylistAction value, {
          Color? color,
        }) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _LxGlassCard(
              cornerRadius: 18,
              onPressed: () => Navigator.of(sheetContext).pop(value),
              insideMargin: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              child: Row(
                children: [
                  Icon(icon, color: color ?? colors.primary, size: 21),
                  const SizedBox(width: 10),
                  mx.MiuixText(
                    label,
                    style: textStyles.body1,
                    color: color ?? colors.onSurfaceContainer,
                  ),
                ],
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                child: mx.MiuixText(
                  playlist.name,
                  style: textStyles.title3,
                  color: colors.onBackground,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              row(Icons.save_alt_rounded, '保存到下载目录', _PlaylistAction.save),
              row(Icons.ios_share_rounded, '分享 .lxmc', _PlaylistAction.share),
              row(
                Icons.delete_outline_rounded,
                '删除歌单',
                _PlaylistAction.delete,
                color: colors.error,
              ),
            ],
          ),
        );
      },
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _PlaylistAction.save:
        await _save(playlist);
      case _PlaylistAction.share:
        await _share(playlist);
      case _PlaylistAction.delete:
        await _delete(playlist);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    final provider = context.watch<LxProvider>();
    final playlists = provider.playlists;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final contentWidth = ContentWidth.resolveWidth(context, screenWidth);
    final sideInset = screenWidth > contentWidth
        ? (screenWidth - contentWidth) / 2
        : 0.0;
    final showBackground =
        Theme.of(context).scaffoldBackgroundColor == Colors.transparent;

    return mx.MiuixScaffold(
      containerColor: showBackground ? Colors.transparent : null,
      topBar: widget.embedded
          ? mx.MiuixTopAppBar(
              color: showBackground ? Colors.transparent : null,
              title: '歌单列表',
              largeTitle: '歌单列表',
              titleColor: colors.onBackground,
              largeTitleColor: colors.onBackground,
              actions: [
                if (_source == _PlaylistSource.online) ...[
                  mx.MiuixIconButton(
                    onPressed: _loadOnlinePlaylists,
                    child: Icon(
                      Icons.refresh_rounded,
                      color: colors.onBackground,
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else ...[
                  mx.MiuixIconButton(
                    onPressed: _create,
                    child: Icon(Icons.add_rounded, color: colors.onBackground),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            )
          : mx.MiuixSmallTopAppBar(
              color: showBackground ? Colors.transparent : null,
              title: '歌单',
              titleColor: colors.onBackground,
              navigationIcon: mx.MiuixIconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: colors.onBackground,
                ),
              ),
            ),
      floatingActionButton: widget.embedded || _source == _PlaylistSource.online
          ? null
          : mx.MiuixFloatingActionButton(
              onPressed: _create,
              containerColor: colors.primary,
              child: Icon(Icons.add_rounded, color: colors.onPrimary),
            ),
      content: (padding) => Padding(
        padding: EdgeInsets.fromLTRB(
          padding.left + sideInset,
          padding.top,
          padding.right + sideInset,
          padding.bottom,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: _buildSourceSwitch(),
            ),
            Expanded(
              child: _source == _PlaylistSource.online
                  ? _buildOnlineContent(context)
                  : playlists.isEmpty
                  ? LxEmptyState(
                      icon: Icons.queue_music_rounded,
                      title: '还没有歌单',
                      subtitle: '点击“新建歌单”创建本地歌单，然后在搜索结果里把喜欢的歌曲加入歌单。',
                      action: LxMiuixButton(
                        label: '新建歌单',
                        icon: Icons.add_rounded,
                        primary: true,
                        onPressed: _create,
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
                      children: [
                        for (final playlist in playlists)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _LxGlassCard(
                              cornerRadius: 24,
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => LxPlaylistDetailPage(
                                    playlistId: playlist.id,
                                  ),
                                ),
                              ),
                              insideMargin: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                6,
                                12,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          colors.primary,
                                          colors.primaryVariant,
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Icon(
                                      Icons.queue_music_rounded,
                                      color: colors.onPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        mx.MiuixText(
                                          playlist.name,
                                          style: textStyles.headline2,
                                          color: colors.onSurfaceContainer,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 3),
                                        mx.MiuixText(
                                          '${playlist.songCount} 首歌曲 · ${_formatDate(playlist.importedAt)}',
                                          style: textStyles.footnote1,
                                          color:
                                              colors.onSurfaceContainerVariant,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  mx.MiuixIconButton(
                                    onPressed: () => _openActions(playlist),
                                    child: Icon(
                                      Icons.more_horiz_rounded,
                                      color: colors.onSurfaceContainerVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dateTime) {
    final y = dateTime.year.toString();
    final m = dateTime.month.toString().padLeft(2, '0');
    final d = dateTime.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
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

class LxPlaylistDetailPage extends StatefulWidget {
  final String playlistId;

  const LxPlaylistDetailPage({super.key, required this.playlistId});

  @override
  State<LxPlaylistDetailPage> createState() => _LxPlaylistDetailPageState();
}

class _LxPlaylistDetailPageState extends State<LxPlaylistDetailPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LxProvider>().ensureLoaded();
    });
  }

  Future<void> _play(Song song, {List<Song>? songs, int? index}) async {
    if (!song.isOnline) {
      showLxMiuixMessage(
        context,
        '这是歌单里的本地歌曲路径，来自电脑端，Android 上无法直接访问',
        long: true,
      );
      return;
    }
    final provider = context.read<LxProvider>();
    if (!provider.supportsSource(song.lxSource ?? '')) {
      showLxMiuixMessage(
        context,
        '未启用支持「${lxSourceLabel(song.lxSource)}」的音源，请先在音源管理中启用',
        long: true,
      );
      return;
    }
    final player = context.read<PlayerProvider>();
    showLxMiuixMessage(context, '正在解析播放：${song.title}');
    if (songs != null && index != null) {
      await playTappedSong(
        player: player,
        songs: songs,
        index: index,
        canQueue: (candidate) =>
            candidate.isOnline &&
            provider.supportsSource(candidate.lxSource ?? ''),
      );
    } else {
      await player.playSong(song);
    }
  }

  Future<void> _playAll(List<Song> songs) async {
    final provider = context.read<LxProvider>();
    final playable = songs
        .where(
          (song) =>
              song.isOnline && provider.supportsSource(song.lxSource ?? ''),
        )
        .toList();
    if (playable.isEmpty) {
      showLxMiuixMessage(context, '歌单里没有可播放的歌曲，请先启用对应平台的音源');
      return;
    }
    final player = context.read<PlayerProvider>();
    await player.playSong(playable.first);
    if (playable.length > 1) {
      await player.insertAfterCurrent(playable.skip(1).toList());
    }
    if (mounted) showLxMiuixMessage(context, '开始播放 ${playable.length} 首歌曲');
  }

  Future<void> _save(LxPlaylist playlist) async {
    final provider = context.read<LxProvider>();
    try {
      await provider.savePlaylistToDownloads(playlist);
      if (!mounted) return;
      showLxMiuixMessage(
        context,
        '已保存：${provider.playlistFileName(playlist)}',
        long: true,
      );
    } catch (error) {
      if (mounted) showLxMiuixMessage(context, '保存失败：$error', long: true);
    }
  }

  Future<void> _share(LxPlaylist playlist) async {
    final provider = context.read<LxProvider>();
    try {
      await provider.sharePlaylist(playlist);
    } catch (error) {
      if (mounted) showLxMiuixMessage(context, '分享失败：$error', long: true);
    }
  }

  Future<void> _openSongActions(
    LxPlaylist playlist,
    Song song,
    Map<String, dynamic> raw,
  ) async {
    final action = await showLxMiuixSheet<_SongAction>(
      context: context,
      builder: (sheetContext) {
        final colors = mx.MiuixTheme.of(sheetContext).colors;
        final textStyles = mx.MiuixTheme.of(sheetContext).textStyles;
        Widget row(
          IconData icon,
          String label,
          _SongAction value, {
          Color? color,
        }) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _LxGlassCard(
              cornerRadius: 18,
              onPressed: () => Navigator.of(sheetContext).pop(value),
              insideMargin: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              child: Row(
                children: [
                  Icon(icon, color: color ?? colors.primary, size: 21),
                  const SizedBox(width: 10),
                  mx.MiuixText(
                    label,
                    style: textStyles.body1,
                    color: color ?? colors.onSurfaceContainer,
                  ),
                ],
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                child: mx.MiuixText(
                  song.title,
                  style: textStyles.title3,
                  color: colors.onBackground,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              row(Icons.play_arrow_rounded, '播放', _SongAction.play),
              row(Icons.playlist_play_rounded, '下一首播放', _SongAction.playNext),
              row(
                Icons.playlist_add_rounded,
                '添加到其他歌单',
                _SongAction.addToPlaylist,
              ),
              row(
                Icons.remove_circle_outline_rounded,
                '从歌单移除',
                _SongAction.remove,
                color: colors.error,
              ),
            ],
          ),
        );
      },
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _SongAction.play:
        await _play(song);
      case _SongAction.playNext:
        final player = context.read<PlayerProvider>();
        if (player.currentSong == null) {
          await _play(song);
        } else {
          await player.insertAfterCurrent([song]);
          if (mounted) {
            showLxMiuixMessage(context, '已设为下一首：${song.title}');
          }
        }
      case _SongAction.addToPlaylist:
        await showLxAddToPlaylistSheet(context, song);
      case _SongAction.remove:
        await _removeSong(playlist, song, raw);
    }
  }

  Future<void> _removeSong(
    LxPlaylist playlist,
    Song song,
    Map<String, dynamic> raw,
  ) async {
    final provider = context.read<LxProvider>();
    final rawId = (raw['id'] ?? '').toString();
    final confirmed = await showLxMiuixDialog<bool>(
      context: context,
      title: '从歌单移除？',
      summary: '将「${song.title}」从「${playlist.name}」中移除。',
      actions: [
        Builder(
          builder: (ctx) => mx.MiuixButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: mx.MiuixText(
              '取消',
              color: mx.MiuixButtonDefaults.buttonColors(ctx).contentColor,
            ),
          ),
        ),
        Builder(
          builder: (ctx) => mx.MiuixButton(
            colors: mx.MiuixButtonDefaults.buttonColorsPrimary(ctx),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: mx.MiuixText(
              '移除',
              color: mx.MiuixButtonDefaults.buttonColorsPrimary(
                ctx,
              ).contentColor,
            ),
          ),
        ),
      ],
    );
    if (confirmed != true) return;
    await provider.removeSongFromPlaylist(playlist.id, rawId);
    if (mounted) showLxMiuixMessage(context, '已移除：${song.title}');
  }

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    final provider = context.watch<LxProvider>();
    final playlist = provider.playlistById(widget.playlistId);
    final showBackground =
        Theme.of(context).scaffoldBackgroundColor == Colors.transparent;
    if (playlist == null) {
      return mx.MiuixScaffold(
        containerColor: showBackground ? Colors.transparent : null,
        topBar: mx.MiuixSmallTopAppBar(
          color: showBackground ? Colors.transparent : null,
          title: '歌单',
          titleColor: colors.onBackground,
          navigationIcon: mx.MiuixIconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: Icon(Icons.arrow_back_rounded, color: colors.onBackground),
          ),
        ),
        content: (padding) => Padding(
          padding: EdgeInsets.fromLTRB(
            padding.left,
            padding.top,
            padding.right,
            padding.bottom,
          ),
          child: const LxEmptyState(
            icon: Icons.playlist_remove_rounded,
            title: '歌单不存在',
            subtitle: '它可能已被删除或重命名。',
          ),
        ),
      );
    }

    final entries = [
      for (final raw in playlist.musicInfos) (raw, LxMusicMapper.toSong(raw)),
    ];
    final songs = [for (final entry in entries) entry.$2];

    return mx.MiuixScaffold(
      containerColor: showBackground ? Colors.transparent : null,
      topBar: mx.MiuixSmallTopAppBar(
        color: showBackground ? Colors.transparent : null,
        title: playlist.name,
        titleColor: colors.onBackground,
        navigationIcon: mx.MiuixIconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: Icon(Icons.arrow_back_rounded, color: colors.onBackground),
        ),
        actions: [
          mx.MiuixIconButton(
            onPressed: () => _save(playlist),
            child: Icon(Icons.save_alt_rounded, color: colors.onBackground),
          ),
          mx.MiuixIconButton(
            onPressed: () => _share(playlist),
            child: Icon(Icons.ios_share_rounded, color: colors.onBackground),
          ),
          const SizedBox(width: 8),
        ],
      ),
      content: (padding) => Padding(
        padding: EdgeInsets.fromLTRB(
          padding.left,
          padding.top,
          padding.right,
          padding.bottom,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: mx.MiuixText(
                      '${songs.length} 首歌曲 · 兼容歌单',
                      style: textStyles.footnote1,
                      color: colors.onSurfaceSecondary,
                    ),
                  ),
                  LxMiuixButton(
                    label: '播放全部',
                    icon: Icons.play_arrow_rounded,
                    primary: true,
                    onPressed: entries.isEmpty ? null : () => _playAll(songs),
                  ),
                ],
              ),
            ),
            Expanded(
              child: entries.isEmpty
                  ? const LxEmptyState(
                      icon: Icons.music_note_outlined,
                      title: '歌单里还没有歌曲',
                      subtitle: '在聚合搜索页点击歌曲右侧的“加入歌单”按钮，即可把歌曲收藏到这里。',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final raw = entries[index].$1;
                        final song = entries[index].$2;
                        final supported =
                            song.isOnline &&
                            provider.supportsSource(song.lxSource ?? '');
                        final subtitle = [
                          if (song.artist.trim().isNotEmpty) song.artist.trim(),
                          if (song.album.trim().isNotEmpty) song.album.trim(),
                        ].join(' · ');
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Opacity(
                            opacity: supported || !song.isOnline ? 1 : 0.62,
                            child: _LxGlassCard(
                              cornerRadius: 20,
                              onPressed: () =>
                                  _play(song, songs: songs, index: index),
                              insideMargin: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                6,
                                10,
                              ),
                              child: Row(
                                children: [
                                  LxCover(
                                    url: song.artworkUri,
                                    size: 52,
                                    radius: 15,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: mx.MiuixText(
                                                song.title,
                                                style: textStyles.headline2,
                                                color:
                                                    colors.onSurfaceContainer,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            LxSourceBadge(
                                              source: song.lxSource ?? '',
                                              compact: true,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            if (!supported)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  right: 4,
                                                ),
                                                child: Icon(
                                                  song.isOnline
                                                      ? Icons
                                                            .lock_outline_rounded
                                                      : Icons.computer_rounded,
                                                  size: 13,
                                                  color: colors.error,
                                                ),
                                              ),
                                            Expanded(
                                              child: mx.MiuixText(
                                                subtitle.isEmpty
                                                    ? '未知歌手'
                                                    : subtitle,
                                                style: textStyles.footnote1,
                                                color: colors
                                                    .onSurfaceContainerVariant,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (song.duration.inSeconds > 0) ...[
                                    const SizedBox(width: 6),
                                    mx.MiuixText(
                                      song.displayDuration,
                                      style: textStyles.footnote2,
                                      color: colors.onSurfaceContainerVariant,
                                    ),
                                  ],
                                  mx.MiuixIconButton(
                                    onPressed: () =>
                                        _openSongActions(playlist, song, raw),
                                    child: Icon(
                                      Icons.more_vert_rounded,
                                      color: colors.onSurfaceContainerVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 歌单页 / 操作面板里的可选项卡片：透明 MiuixCard + 磨砂玻璃底。
///
/// 不依赖背景图功能；开启时透出模糊背景，关闭时保留半透明玻璃底。
class _LxGlassCard extends StatelessWidget {
  const _LxGlassCard({
    required this.child,
    required this.cornerRadius,
    required this.insideMargin,
    this.onPressed,
  });

  final Widget child;
  final double cornerRadius;
  final EdgeInsetsGeometry insideMargin;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final bool hasBackgroundImage =
        Theme.of(context).scaffoldBackgroundColor == Colors.transparent;
    return FrostedGlass(
      borderRadius: BorderRadius.circular(cornerRadius),
      tintColor: colors.surfaceContainer,
      tintAlpha: 0.48,
      blurRadius: hasBackgroundImage ? 24 : 0,
      child: mx.MiuixCard(
        cornerRadius: cornerRadius,
        colors: mx.MiuixCardColors(
          color: Colors.transparent,
          contentColor: colors.onSurfaceContainer,
        ),
        onPressed: onPressed,
        insideMargin: insideMargin,
        child: child,
      ),
    );
  }
}
