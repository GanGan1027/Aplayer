// 设置页可折叠分组（Miuix 行 + 自绘展开态，不读写 PageStorage）。
//
// 为什么不用 ExpansionTile：设置页列表带 PageStorageKey，ExpansionTile 的
// 展开态会与页内 SelectableText 的滚动偏移串台（docs/agents/troubleshooting.md
// §4.15 的真实事故：整块变成「此处内容加载出错」）。自绘 header + 局部
// setState 不写 PageStorage，天然安全（与 audio_offload_page_body.dart:59 同款）。
//
// 索引生成器安全前提：本组件是项目内类，gen_settings_search_index.dart 的
// _followWidgetClass 会跟进 build。因此折叠区的设置项内容必须通过 [builder]
// 闭包传入 —— 生成器跟进类定义时只看到 builder(context) 调用，不会展开
// 调用处的内容。切勿把设置项内联在本 build 方法体内。
import 'package:dpad/dpad.dart';
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';

import '../../core/build_flags.dart';
import '../../core/utils/app_haptics.dart';
import 'settings_miuix.dart';
import 'settings_navigation.dart';

class SettingsCollapsibleSection extends StatefulWidget {
  const SettingsCollapsibleSection({
    super.key,
    required this.title,
    required this.childCount,
    required this.builder,
    this.defaultExpanded = false,
  });

  /// 标题，如「更多设置」/「高级设置」
  final String title;

  /// 括号里显示的条目数
  final int childCount;

  /// 展开后的内容构建器。设置项必须在此闭包内，不能内联本组件 build。
  final Widget Function(ColorScheme colorScheme) builder;

  final bool defaultExpanded;

  @override
  State<SettingsCollapsibleSection> createState() =>
      _SettingsCollapsibleSectionState();
}

class _SettingsCollapsibleSectionState
    extends State<SettingsCollapsibleSection> {
  late bool _expanded = widget.defaultExpanded;

  void _toggle() {
    AppHaptics.lightImpact(HapticCategory.control);
    setState(() => _expanded = !_expanded);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: kSettingsRevealAllSections,
      builder: (context, revealAll, _) {
        final colorScheme = Theme.of(context).colorScheme;
        // 搜索/关联卡片跳转时强制展开；用户手点 header 则按本地 _expanded。
        final expanded = _expanded || revealAll;
        void toggle() {
          // 用户手动操作时复位 revealAll，让本组件的记忆态接管。
          if (revealAll) kSettingsRevealAllSections.value = false;
          _toggle();
        }

        final header = Semantics(
          button: true,
          expanded: expanded,
          child: SettingsMiuixCard(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: mx.MiuixBasicComponent(
              title: '${widget.title} (${widget.childCount})',
              endActions: [
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  color: mx.MiuixTheme.of(context).colors.primary,
                  size: 20,
                ),
              ],
              onClick: toggle,
            ),
          ),
        );
        final child = expanded
            ? widget.builder(colorScheme)
            : const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            kTvBuild ? DpadFocusable(onSelect: toggle, child: header) : header,
            child,
          ],
        );
      },
    );
  }
}
