import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/lx_provider.dart';
import '../../services/lx/lx_models.dart';
import 'lx_miuix_ui.dart';
import 'lx_playlists_page.dart';
import 'lx_widgets.dart';

class LxSourcesPage extends StatefulWidget {
  const LxSourcesPage({super.key});

  @override
  State<LxSourcesPage> createState() => _LxSourcesPageState();
}

class _LxSourcesPageState extends State<LxSourcesPage> {
  String? _busyLabel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LxProvider>().ensureLoaded();
    });
  }

  Future<void> _runImport(Future<void> Function() action) async {
    if (_busyLabel != null) return;
    setState(() => _busyLabel = '正在运行并校验音源脚本…');
    try {
      await action();
    } catch (error) {
      if (mounted) showLxMiuixMessage(context, error.toString(), long: true);
    } finally {
      if (mounted) setState(() => _busyLabel = null);
    }
  }

  Future<void> _pickFile() async {
    final provider = context.read<LxProvider>();
    final file = await openFile();
    if (file == null) return;
    await _runImport(() async {
      final script = await file.readAsString();
      await provider.importSourceScript(script: script, fileName: file.name);
      if (mounted) showLxMiuixMessage(context, '音源已导入：${file.name}');
    });
  }

  Future<void> _importUrl() async {
    final provider = context.read<LxProvider>();
    if (!mounted) return;
    final url = await _showTextDialog(
      context,
      title: '从 URL 导入音源',
      summary: '输入自定义源 JS 的 http(s) 地址。',
      label: 'https://example.com/lx_source.js',
      singleLine: true,
    );
    if (url == null || !mounted) return;
    await _runImport(() async {
      final record = await provider.importSourceFromUrl(url);
      if (mounted) showLxMiuixMessage(context, '音源已导入：${record.metadata.name}');
    });
  }

  Future<void> _pasteScript() async {
    final provider = context.read<LxProvider>();
    if (!mounted) return;
    final script = await _showTextDialog(
      context,
      title: '粘贴音源脚本',
      summary: '脚本须包含 globalThis.lx 的 request/on/send 与 inited 初始化事件。',
      label: '粘贴 JS 脚本…',
      singleLine: false,
      monospace: true,
    );
    if (script == null || !mounted) return;
    await _runImport(() async {
      final record = await provider.importSourceScript(
        script: script,
        fileName: 'pasted_source.js',
      );
      if (mounted) showLxMiuixMessage(context, '音源已导入：${record.metadata.name}');
    });
  }

  Future<void> _remove(LxSourceRecord record) async {
    final provider = context.read<LxProvider>();
    final confirmed = await showLxMiuixDialog<bool>(
      context: context,
      title: '删除自定义音源？',
      summary: '将删除「${record.metadata.name}」的脚本与能力配置。',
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
    await provider.removeSource(record.id);
    if (mounted) showLxMiuixMessage(context, '已删除音源：${record.metadata.name}');
  }

  Future<String?> _showTextDialog(
    BuildContext context, {
    required String title,
    required String summary,
    required String label,
    required bool singleLine,
    bool monospace = false,
  }) async {
    final controller = TextEditingController();
    final colors = mx.MiuixTheme.of(context).colors;
    final result = await showLxMiuixDialog<String>(
      context: context,
      title: title,
      summary: summary,
      contentBuilder: (dialogContext) {
        return SizedBox(
          height: singleLine ? null : 220,
          child: mx.MiuixTextField(
            controller: controller,
            autofocus: true,
            singleLine: singleLine,
            maxLines: singleLine ? 1 : 12,
            minLines: singleLine ? 1 : 8,
            label: label,
            useLabelAsPlaceholder: true,
            textStyle: monospace
                ? TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: colors.onBackground,
                  )
                : null,
            textInputAction: singleLine
                ? TextInputAction.done
                : TextInputAction.newline,
            onSubmitted: singleLine
                ? (value) {
                    final v = value.trim();
                    if (v.isNotEmpty) Navigator.of(dialogContext).pop(v);
                  }
                : null,
          ),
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
              '导入',
              color: mx.MiuixButtonDefaults.buttonColorsPrimary(
                ctx,
              ).contentColor,
            ),
          ),
        ),
      ],
    );
    controller.dispose();
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    final provider = context.watch<LxProvider>();
    final sources = provider.sources;
    final showBackground =
        Theme.of(context).scaffoldBackgroundColor == Colors.transparent;

    return mx.MiuixScaffold(
      containerColor: showBackground ? Colors.transparent : null,
      topBar: mx.MiuixSmallTopAppBar(
        color: showBackground ? Colors.transparent : null,
        title: '自定义音源',
        titleColor: colors.onBackground,
        navigationIcon: mx.MiuixIconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: Icon(Icons.arrow_back_rounded, color: colors.onBackground),
        ),
        actions: [
          mx.MiuixIconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const LxPlaylistsPage()),
            ),
            child: Icon(Icons.queue_music_rounded, color: colors.onBackground),
          ),
          const SizedBox(width: 8),
        ],
      ),
      content: (padding) => Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              padding.top + 12,
              16,
              padding.bottom + 32,
            ),
            children: [
              mx.MiuixCard(
                cornerRadius: 26,
                colors: mx.MiuixCardColors(
                  color: colors.tertiaryContainer,
                  contentColor: colors.onTertiaryContainer,
                ),
                insideMargin: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            Icons.extension_rounded,
                            color: colors.onPrimary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: mx.MiuixText(
                            '自定义源',
                            style: textStyles.title3,
                            color: colors.onTertiaryContainer,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    mx.MiuixText(
                      '支持事件式 JS 源脚本（globalThis.lx API）。导入时会在本机隔离 WebView 中运行一次，校验 inited 能力表，再保存到应用私有目录。',
                      color: colors.onTertiaryContainer,
                      fontSize: 13,
                      height: 1.55,
                    ),
                    const SizedBox(height: 8),
                    mx.MiuixText(
                      '脚本只负责把歌曲信息解析为音频 URL；搜索由本应用的五个平台适配器完成。请只导入可信来源的脚本。',
                      style: textStyles.footnote1,
                      color: colors.onTertiaryContainer,
                      height: 1.5,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  LxMiuixButton(
                    label: '导入 JS 文件',
                    icon: Icons.file_open_rounded,
                    primary: true,
                    onPressed: _busyLabel == null ? _pickFile : null,
                  ),
                  LxMiuixButton(
                    label: '从 URL 导入',
                    icon: Icons.link_rounded,
                    onPressed: _busyLabel == null ? _importUrl : null,
                  ),
                  LxMiuixButton(
                    label: '粘贴脚本',
                    icon: Icons.content_paste_rounded,
                    onPressed: _busyLabel == null ? _pasteScript : null,
                  ),
                ],
              ),
              if (_busyLabel != null) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    const mx.MiuixCircularProgressIndicator(size: 18),
                    const SizedBox(width: 10),
                    mx.MiuixText(
                      _busyLabel!,
                      color: colors.onSurfaceSecondary,
                      fontSize: 13,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  mx.MiuixSmallTitle(
                    '已导入音源',
                    insideMargin: EdgeInsets.zero,
                    textColor: colors.onBackgroundVariant,
                  ),
                  const Spacer(),
                  mx.MiuixText(
                    '${sources.length} 个',
                    color: colors.onSurfaceSecondary,
                    fontSize: 13,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (!provider.isLoaded && provider.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: mx.MiuixCircularProgressIndicator()),
                )
              else if (sources.isEmpty)
                const LxEmptyState(
                  icon: Icons.extension_off_rounded,
                  title: '还没有自定义音源',
                  subtitle: '导入一个你自己的音源脚本，再开始播放在线歌曲。',
                )
              else
                for (final record in sources)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _SourceCard(
                      record: record,
                      busy: _busyLabel != null,
                      onToggle: (value) async {
                        await provider.setSourceEnabled(record.id, value);
                      },
                      onDelete: () => _remove(record),
                    ),
                  ),
            ],
          ),
          if (_busyLabel != null)
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: mx.MiuixLinearProgressIndicator(height: 2),
            ),
        ],
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  final LxSourceRecord record;
  final bool busy;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  const _SourceCard({
    required this.record,
    required this.busy,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    final meta = record.metadata;

    return mx.MiuixCard(
      cornerRadius: 24,
      colors: mx.MiuixCardColors(
        color: colors.surfaceContainer,
        contentColor: colors.onSurfaceContainer,
      ),
      insideMargin: const EdgeInsets.fromLTRB(14, 12, 6, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.music_note_rounded,
                  color: colors.onTertiaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: mx.MiuixText(
                            meta.name,
                            style: textStyles.headline2,
                            color: colors.onSurfaceContainer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (meta.version.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          mx.MiuixText(
                            'v${meta.version}',
                            style: textStyles.footnote2,
                            color: colors.onSurfaceContainerVariant,
                          ),
                        ],
                      ],
                    ),
                    if (meta.description.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      mx.MiuixText(
                        meta.description,
                        style: textStyles.footnote1,
                        color: colors.onSurfaceContainerVariant,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (meta.author.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      mx.MiuixText(
                        'by ${meta.author}',
                        style: textStyles.footnote2,
                        color: colors.onSurfaceContainerVariant,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              mx.MiuixSwitch(
                value: record.enabled,
                onChanged: busy ? null : onToggle,
              ),
              mx.MiuixIconButton(
                onPressed: busy ? null : onDelete,
                child: Icon(
                  Icons.delete_outline_rounded,
                  color: colors.onSurfaceContainerVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (record.supportedSources.isEmpty)
            mx.MiuixText(
              '未声明可用平台',
              style: textStyles.footnote1,
              color: colors.error,
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final source in kLxOnlineSources)
                  if (record.capabilities[source]?.providesMusicUrl == true)
                    _CapabilityPill(
                      source: source,
                      qualitys: record.qualitiesFor(source),
                      disabled: !record.enabled,
                    ),
              ],
            ),
          if (!record.enabled) ...[
            const SizedBox(height: 8),
            mx.MiuixText(
              '已停用：搜索仍可显示结果，但播放解析会跳过这个脚本。',
              style: textStyles.footnote2,
              color: colors.onSurfaceContainerVariant,
            ),
          ],
          if (record.sourceUrl != null && record.sourceUrl!.isNotEmpty) ...[
            const SizedBox(height: 6),
            mx.MiuixText(
              record.sourceUrl!,
              style: textStyles.footnote2,
              color: colors.onSurfaceContainerVariant,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

class _CapabilityPill extends StatelessWidget {
  final String source;
  final List<String> qualitys;
  final bool disabled;

  const _CapabilityPill({
    required this.source,
    required this.qualitys,
    required this.disabled,
  });

  @override
  Widget build(BuildContext context) {
    final color = lxSourceColor(source);
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: disabled ? 0.05 : 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: mx.MiuixText(
        '${lxSourceLabel(source).replaceAll('音乐', '')}${qualitys.isEmpty ? '' : ' · ${qualitys.join('/')}'}',
        style: textStyles.footnote2,
        color: disabled ? colors.disabledOnSurface : color,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
