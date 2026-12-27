import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/layout/page_layout.dart';
import '../../core/playback/playback_tap.dart';
import '../../data/models/song.dart';
import '../../providers/lx_provider.dart';
import '../../providers/player_provider.dart';
import '../../services/lx/lx_models.dart';
import '../../services/lx/lx_search_service.dart';
import '../../widgets/frosted_glass.dart';
import 'lx_miuix_ui.dart';
import 'lx_widgets.dart';

/// 多平台聚合搜索页（Miuix / HyperOS 风格）。
///
/// [sources] 为空时搜索全部五个平台；传入 `['wy']` 时只搜索网易云。
class LxSearchPage extends StatefulWidget {
  final List<String>? sources;
  final String? title;

  const LxSearchPage({super.key, this.sources, this.title});

  @override
  State<LxSearchPage> createState() => _LxSearchPageState();
}

class _LxSearchPageState extends State<LxSearchPage> {
  final TextEditingController _queryController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late final Set<String> _selectedSources;

  List<LxPlatformResult> _results = const [];
  bool _searching = false;
  String _lastQuery = '';
  int _searchGeneration = 0;

  @override
  void initState() {
    super.initState();
    _selectedSources = _availableSources.toSet();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LxProvider>().ensureLoaded();
    });
  }

  List<String> get _availableSources => widget.sources == null
      ? kLxOnlineSources
      : kLxOnlineSources
            .where(widget.sources!.contains)
            .toList(growable: false);

  @override
  void dispose() {
    _queryController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _queryController.text.trim();
    if (query.isEmpty) {
      showLxMiuixMessage(context, '先输入歌名或歌手');
      return;
    }
    final sources = _availableSources
        .where(_selectedSources.contains)
        .toList(growable: false);
    if (sources.isEmpty) {
      showLxMiuixMessage(context, '至少选择一个搜索平台');
      return;
    }
    _focusNode.unfocus();
    final generation = ++_searchGeneration;
    setState(() {
      _searching = true;
      _lastQuery = query;
      _results = const [];
    });
    final results = await LxSearchService.instance.searchAll(
      query,
      sources: sources,
      limit: 20,
    );
    if (!mounted || generation != _searchGeneration) return;
    setState(() {
      _results = results;
      _searching = false;
    });
  }

  /// 五个平台的结果交错合并，避免结果看起来像按平台分组的一串列表。
  List<Song> get _allSongs {
    final lists = [for (final result in _results) result.songs];
    final maxLength = lists.fold<int>(
      0,
      (longest, list) => list.length > longest ? list.length : longest,
    );
    return [
      for (var i = 0; i < maxLength; i++)
        for (final list in lists)
          if (i < list.length) list[i],
    ];
  }

  Future<void> _play(Song song, int index) async {
    final provider = context.read<LxProvider>();
    final source = song.lxSource ?? '';
    if (!provider.supportsSource(source)) {
      showLxMiuixMessage(
        context,
        '未启用支持「${lxSourceLabel(source)}」的音源，请先在「设置 → 音源导入」中导入并启用',
        long: true,
      );
      return;
    }
    final player = context.read<PlayerProvider>();
    showLxMiuixMessage(context, '正在解析播放：${song.title}');
    await playTappedSong(
      player: player,
      songs: _allSongs,
      index: index,
      canQueue: (candidate) =>
          candidate.isOnline &&
          provider.supportsSource(candidate.lxSource ?? ''),
    );
  }

  Future<void> _playAll() async {
    final provider = context.read<LxProvider>();
    final playable = _allSongs
        .where(
          (song) =>
              song.isOnline && provider.supportsSource(song.lxSource ?? ''),
        )
        .toList();
    if (playable.isEmpty) {
      showLxMiuixMessage(context, '当前结果没有可播放的歌曲，请先在「设置 → 音源导入」启用对应平台音源');
      return;
    }
    final player = context.read<PlayerProvider>();
    await player.playSong(playable.first);
    if (playable.length > 1) {
      await player.insertAfterCurrent(playable.skip(1).toList());
    }
    if (mounted) showLxMiuixMessage(context, '开始播放 ${playable.length} 首歌曲');
  }

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final provider = context.watch<LxProvider>();
    final enabledPlatforms = provider.supportedSources;
    final songs = _allSongs;
    final errors = _results.where((r) => r.hasError).toList();
    final canPop = Navigator.of(context).canPop();
    final showBackground =
        Theme.of(context).scaffoldBackgroundColor == Colors.transparent;

    return mx.MiuixScaffold(
      containerColor: showBackground ? Colors.transparent : null,
      topBar: mx.MiuixSmallTopAppBar(
        color: showBackground ? Colors.transparent : null,
        title: widget.title ?? '聚合搜索',
        titleColor: colors.onBackground,
        navigationIcon: canPop
            ? mx.MiuixIconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: colors.onBackground,
                ),
              )
            : null,
      ),
      content: (padding) => ContentWidth(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                padding.left + 16,
                padding.top + 8,
                padding.right + 16,
                0,
              ),
              child: Container(
                height: 54,
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(27),
                  border: Border.all(
                    color: colors.onSurfaceSecondary.withValues(alpha: 0.18),
                  ),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    Icon(
                      Icons.search_rounded,
                      size: 21,
                      color: colors.onSurfaceSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _queryController,
                        focusNode: _focusNode,
                        style: TextStyle(
                          color: colors.onSurfaceContainer,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                        cursorColor: colors.primary,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _search(),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: '搜索歌曲、歌手或专辑',
                          hintStyle: TextStyle(
                            color: colors.onSurfaceSecondary,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: TextButton(
                        onPressed: _searching ? null : _search,
                        style: TextButton.styleFrom(
                          foregroundColor: colors.primary,
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          minimumSize: const Size(0, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text('搜索'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 38,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _availableSources.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final source = _availableSources[index];
                  return _PlatformChip(
                    source: source,
                    selected: _selectedSources.contains(source),
                    enabled: enabledPlatforms.contains(source),
                    onTap: _searching
                        ? null
                        : () {
                            setState(() {
                              if (_selectedSources.contains(source)) {
                                _selectedSources.remove(source);
                              } else {
                                _selectedSources.add(source);
                              }
                            });
                          },
                  );
                },
              ),
            ),
            if (_searching)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: mx.MiuixLinearProgressIndicator(),
              ),
            Expanded(
              child: _searching
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const mx.MiuixCircularProgressIndicator(),
                          const SizedBox(height: 12),
                          mx.MiuixText(
                            '正在搜索…',
                            color: colors.onSurfaceSecondary,
                            fontSize: 13,
                          ),
                        ],
                      ),
                    )
                  : _lastQuery.isEmpty
                  ? _buildEmptyState(context)
                  : songs.isEmpty && errors.isEmpty
                  ? const LxEmptyState(
                      icon: Icons.search_off_rounded,
                      title: '没有找到歌曲',
                      subtitle: '换一个关键词，或检查网络后重试',
                    )
                  : _buildResultList(context, songs, errors, provider),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    const suggestions = ['周杰伦', '林俊杰', 'Beyond', '薛之谦', '纯音乐'];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.manage_search_rounded,
                size: 40,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 18),
            mx.MiuixText(
              '想听点什么？',
              style: textStyles.title3,
              color: colors.onBackground,
            ),
            const SizedBox(height: 6),
            mx.MiuixText(
              '一次搜索五个平台，选一个平台试听',
              style: textStyles.footnote1,
              color: colors.onSurfaceSecondary,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final keyword in suggestions)
                  ActionChip(
                    label: Text(keyword),
                    onPressed: () {
                      _queryController.text = keyword;
                      _search();
                    },
                    backgroundColor: colors.surfaceContainer,
                    side: BorderSide(
                      color: colors.onSurfaceSecondary.withValues(alpha: 0.2),
                    ),
                    labelStyle: textStyles.footnote1.copyWith(
                      color: colors.onSurfaceContainer,
                      fontWeight: FontWeight.w600,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultList(
    BuildContext context,
    List<Song> songs,
    List<LxPlatformResult> errors,
    LxProvider provider,
  ) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          mx.MiuixText(
                            '“$_lastQuery”',
                            style: textStyles.title3,
                            color: colors.onBackground,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          mx.MiuixText(
                            '${_results.length} 个平台 · 共 ${songs.length} 首',
                            style: textStyles.footnote2,
                            color: colors.onSurfaceSecondary,
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: songs.isEmpty ? null : _playAll,
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('播放全部'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final result in _results)
                      _PlatformSummaryChip(result: result),
                  ],
                ),
                if (errors.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: mx.MiuixText(
                      '部分平台搜索失败：${errors.map((e) => '${e.label}（${e.error}）').join('，')}',
                      style: textStyles.footnote1,
                      color: colors.onErrorContainer,
                    ),
                  ),
                ],
                const SizedBox(height: 2),
              ],
            ),
          ),
        ),
        if (songs.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: LxEmptyState(
              icon: Icons.search_off_rounded,
              title: '没有找到歌曲',
              subtitle: '换一个关键词，或检查网络后重试',
            ),
          )
        else
          SliverLayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.crossAxisExtent >= 1260
                  ? 3
                  : constraints.crossAxisExtent >= 680
                  ? 2
                  : 1;
              Widget buildTile(BuildContext context, int index) {
                final song = songs[index];
                final source = song.lxSource ?? '';
                final supported = provider.supportsSource(source);
                return _LxSearchTile(
                  song: song,
                  supported: supported,
                  onTap: () => _play(song, index),
                  onAdd: () => showLxAddToPlaylistSheet(context, song),
                );
              }

              if (columns == 1) {
                return SliverList.builder(
                  itemCount: songs.length,
                  itemBuilder: buildTile,
                );
              }
              return SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisExtent: 92,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 2,
                ),
                delegate: SliverChildBuilderDelegate(
                  buildTile,
                  childCount: songs.length,
                ),
              );
            },
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ],
    );
  }
}

class _PlatformChip extends StatelessWidget {
  final String source;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  const _PlatformChip({
    required this.source,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? colors.primary : colors.surfaceContainer,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(
            color: selected
                ? colors.primary
                : colors.onSurfaceSecondary.withValues(alpha: 0.22),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: selected
                    ? colors.onPrimary
                    : enabled
                    ? lxSourceColor(source)
                    : colors.onSurfaceSecondary.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            mx.MiuixText(
              lxSourceLabel(source).replaceAll('音乐', ''),
              style: textStyles.footnote1,
              color: selected ? colors.onPrimary : colors.onSurfaceContainer,
              fontWeight: FontWeight.w600,
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

class _PlatformSummaryChip extends StatelessWidget {
  final LxPlatformResult result;

  const _PlatformSummaryChip({required this.result});

  @override
  Widget build(BuildContext context) {
    final color = lxSourceColor(result.source);
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: result.hasError
            ? colors.errorContainer
            : color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(12),
      ),
      child: mx.MiuixText(
        result.hasError
            ? '${result.label.replaceAll('音乐', '')} · 失败'
            : '${result.label.replaceAll('音乐', '')} · ${result.songs.length}',
        style: textStyles.footnote2,
        color: result.hasError ? colors.error : color,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _LxSearchTile extends StatelessWidget {
  final Song song;
  final bool supported;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  const _LxSearchTile({
    required this.song,
    required this.supported,
    required this.onTap,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    final bool hasBackgroundImage =
        Theme.of(context).scaffoldBackgroundColor == Colors.transparent;
    final source = song.lxSource ?? '';
    final subtitle = [
      if (song.artist.trim().isNotEmpty) song.artist.trim(),
      if (song.album.trim().isNotEmpty) song.album.trim(),
      if (song.duration.inSeconds > 0) song.displayDuration,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Opacity(
        opacity: supported ? 1 : 0.62,
        child: FrostedGlass(
          borderRadius: BorderRadius.circular(20),
          tintColor: colors.surfaceContainer,
          tintAlpha: 0.48,
          blurRadius: hasBackgroundImage ? 24 : 0,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
                child: Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        LxCover(url: song.artworkUri, size: 56, radius: 15),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: colors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colors.surfaceContainer,
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              Icons.play_arrow_rounded,
                              size: 14,
                              color: colors.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: mx.MiuixText(
                                  song.title,
                                  style: textStyles.headline2,
                                  color: colors.onSurfaceContainer,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              LxSourceBadge(source: source, compact: true),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              if (!supported) ...[
                                Icon(
                                  Icons.lock_outline_rounded,
                                  size: 13,
                                  color: colors.error,
                                ),
                                const SizedBox(width: 4),
                              ],
                              Expanded(
                                child: mx.MiuixText(
                                  subtitle.isEmpty ? '未知歌手' : subtitle,
                                  style: textStyles.footnote1,
                                  color: colors.onSurfaceContainerVariant,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 2),
                    mx.MiuixIconButton(
                      onPressed: onAdd,
                      child: Icon(
                        Icons.playlist_add_rounded,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
