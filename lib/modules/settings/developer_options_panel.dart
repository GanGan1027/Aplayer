import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:material_ui/material_ui.dart' as material;

import '../../core/services/developer_options.dart';

/// 开发者选项的开启/关闭按钮卡片。
///
/// 使用 GitHub 高星组件库 Fluent UI（bdlukaa/fluent_ui）的 Card/InfoLabel/
/// FilledButton 实现；仅在开发者选项页内使用，不影响应用其余 Miuix 主题。
class DeveloperOptionsControlCard extends material.StatelessWidget {
  const DeveloperOptionsControlCard({super.key});

  @override
  material.Widget build(material.BuildContext context) {
    final brightness = material.Theme.of(context).brightness;
    // 仅给 Fluent 控件局部补上其本地化代理，避免宿主 MaterialApp 未注册
    // FluentLocalizations 时（尤其是 Debug/Widget 测试）触发断言；同时保留
    // 外围 Material/Widgets 既有的本地化代理，不影响现有 Miuix 页面。
    return material.Localizations.override(
      context: context,
      delegates: const [fluent.FluentLocalizations.delegate],
      child: material.ListenableBuilder(
        listenable: DeveloperOptions.instance,
        builder: (context, _) {
          final enabled = DeveloperOptions.instance.enabled;
          return fluent.FluentTheme(
            data: fluent.FluentThemeData(brightness: brightness),
            child: fluent.Card(
              padding: const material.EdgeInsetsDirectional.all(16),
              borderRadius: const material.BorderRadius.all(
                material.Radius.circular(18),
              ),
              child: material.Column(
                crossAxisAlignment: material.CrossAxisAlignment.start,
                children: [
                  fluent.InfoLabel(label: '开发者选项'),
                  const material.SizedBox(height: 6),
                  material.Text(
                    enabled
                        ? '已开启。高级界面调节显示在下方，建议调整前记录当前数值。'
                        : '默认关闭。开启后才会显示高级界面调节（显示大小、导航布局、车机尺寸、界面背景、播放页样式等）。',
                    style: const material.TextStyle(fontSize: 13, height: 1.45),
                  ),
                  const material.SizedBox(height: 12),
                  fluent.FilledButton(
                    onPressed: () => unawaited(
                      DeveloperOptions.instance.setEnabled(!enabled),
                    ),
                    child: material.Row(
                      mainAxisSize: material.MainAxisSize.min,
                      children: [
                        material.Icon(
                          enabled
                              ? material.Icons.lock_outline_rounded
                              : material.Icons.developer_mode_rounded,
                          size: 16,
                        ),
                        const material.SizedBox(width: 8),
                        material.Text(enabled ? '关闭开发者选项' : '开启开发者选项'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
