import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';

/// 「设置 → 音源导入 → 使用教程」页面。
class LxSourceTutorialPage extends StatelessWidget {
  const LxSourceTutorialPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    final showBackground =
        Theme.of(context).scaffoldBackgroundColor == Colors.transparent;
    return mx.MiuixScaffold(
      containerColor: showBackground ? Colors.transparent : null,
      topBar: mx.MiuixSmallTopAppBar(
        color: showBackground ? Colors.transparent : null,
        title: '使用教程',
        titleColor: colors.onBackground,
        navigationIcon: mx.MiuixIconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: Icon(Icons.arrow_back_rounded, color: colors.onBackground),
        ),
      ),
      content: (padding) => ListView(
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
                        Icons.school_rounded,
                        color: colors.onPrimary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: mx.MiuixText(
                        '音源导入教程',
                        style: textStyles.title3,
                        color: colors.onTertiaryContainer,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                mx.MiuixText(
                  '把 LX Music 兼容的 JS 自定义源导入后，应用会用已启用的音源解析歌曲的播放地址。搜索由应用内五平台适配器完成，不需要音源脚本提供搜索。',
                  color: colors.onTertiaryContainer,
                  fontSize: 13,
                  height: 1.55,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _TutorialStep(index: 1, text: '进入「设置 → 音源导入」，点击「导入 / 管理音源」。'),
          const _TutorialStep(
            index: 2,
            text: '选择「导入 JS 文件」、「从 URL 导入」或「粘贴脚本」。',
          ),
          const _TutorialStep(
            index: 3,
            text:
                '导入时应用会在本机的隔离 WebView 中执行并校验脚本能力；需要声明 lx.send(inited, ...) 才能保存。',
          ),
          const _TutorialStep(index: 4, text: '在音源列表中确认支持的平台和音质，并打开右侧开关启用。'),
          const _TutorialStep(
            index: 5,
            text: '回到首页搜索歌曲，选择平台后点击播放；播放时由对应平台的已启用音源解析地址。',
          ),
          const _TutorialStep(index: 6, text: '歌单导入、导出和删除在「设置 → LX歌单导入」中管理。'),
          const SizedBox(height: 16),
          mx.MiuixCard(
            cornerRadius: 18,
            colors: mx.MiuixCardColors(
              color: colors.surfaceContainer,
              contentColor: colors.onSurfaceContainer,
            ),
            insideMargin: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 11,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: colors.onSurfaceContainerVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: mx.MiuixText(
                    '音源脚本只负责获取音频播放地址，应用不会把音乐缓存或替换成其他音源。请只导入来源可信的脚本。',
                    style: textStyles.footnote2,
                    color: colors.onSurfaceContainerVariant,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TutorialStep extends StatelessWidget {
  final int index;
  final String text;

  const _TutorialStep({required this.index, required this.text});

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: mx.MiuixCard(
        cornerRadius: 18,
        colors: mx.MiuixCardColors(
          color: colors.surfaceContainer,
          contentColor: colors.onSurfaceContainer,
        ),
        insideMargin: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: mx.MiuixText(
                '$index',
                style: textStyles.footnote1,
                color: colors.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: mx.MiuixText(
                text,
                style: textStyles.body2,
                color: colors.onSurfaceContainer,
                height: 1.55,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
