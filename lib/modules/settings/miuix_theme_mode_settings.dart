import 'dart:async';

import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/animations/lucian_motion.dart';
import '../../providers/theme_provider.dart';
import 'settings_page.dart';

/// Adds the Miuix "深浅色模式" settings category (system / light / dark).
///
/// The app already has a full appearance page with theme mode, colors, fonts
/// and navigation options. This category gives the three most-used appearance
/// modes a direct, Miuix-styled entry inside Settings.
void registerMiuixThemeModeSettings() {
  const categoryTitle = '深浅色模式';
  final categories = SettingsPage.extraCategories ?? [];
  if (categories.every((item) => item.$1 != categoryTitle)) {
    SettingsPage.extraCategories = [
      ...categories,
      (
        categoryTitle,
        Icons.dark_mode,
        (ColorScheme colorScheme) => const MiuixThemeModePanel(),
      ),
    ];
  }

  final entries = SettingsPage.extraSearchIndexEntries ?? [];
  const extraEntries = <({String label, String category, String aliases})>[
    (
      label: '深浅色模式',
      category: categoryTitle,
      aliases: '主题模式 外观 深色模式 浅色模式 跟随系统 夜间模式 dark light system',
    ),
    (
      label: '深色模式',
      category: categoryTitle,
      aliases: 'dark mode 夜间 黑色 主题 跟随系统 浅色',
    ),
    (label: '浅色模式', category: categoryTitle, aliases: 'light mode 白天 亮色 主题 深色'),
    (
      label: '跟随系统',
      category: categoryTitle,
      aliases: 'system 自动 跟随 Android 深色 浅色',
    ),
  ];
  final merged = [...entries];
  for (final entry in extraEntries) {
    if (merged.every((item) => item.label != entry.label)) {
      merged.add(entry);
    }
  }
  SettingsPage.extraSearchIndexEntries = merged;
}

class MiuixThemeModePanel extends StatelessWidget {
  const MiuixThemeModePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    final mode = context.watch<ThemeProvider>().themeMode;

    void setMode(ThemeMode value) {
      unawaited(context.read<ThemeProvider>().setThemeMode(value));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          mx.MiuixText(
            '外观模式',
            style: textStyles.subtitle,
            color: colors.onBackgroundVariant,
          ),
          const SizedBox(height: 8),
          LucianReveal(
            delay: const Duration(milliseconds: 20),
            duration: const Duration(milliseconds: 450),
            fadeDuration: const Duration(milliseconds: 300),
            beginOffset: const Offset(-0.06, 0),
            child: _ThemeModeOption(
              icon: Icons.brightness_auto,
              title: '跟随系统',
              subtitle: '随系统深色 / 浅色自动切换',
              selected: mode == ThemeMode.system,
              onTap: () => setMode(ThemeMode.system),
            ),
          ),
          const SizedBox(height: 8),
          LucianReveal(
            delay: const Duration(milliseconds: 55),
            duration: const Duration(milliseconds: 450),
            fadeDuration: const Duration(milliseconds: 300),
            beginOffset: const Offset(-0.06, 0),
            child: _ThemeModeOption(
              icon: Icons.light_mode,
              title: '浅色',
              subtitle: '始终使用浅色外观',
              selected: mode == ThemeMode.light,
              onTap: () => setMode(ThemeMode.light),
            ),
          ),
          const SizedBox(height: 8),
          LucianReveal(
            delay: const Duration(milliseconds: 90),
            duration: const Duration(milliseconds: 450),
            fadeDuration: const Duration(milliseconds: 300),
            beginOffset: const Offset(-0.06, 0),
            child: _ThemeModeOption(
              icon: Icons.dark_mode,
              title: '深色',
              subtitle: '始终使用深色外观',
              selected: mode == ThemeMode.dark,
              onTap: () => setMode(ThemeMode.dark),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: mx.MiuixText(
              '选择后立即生效，并在下次启动时保留。跟随系统时会随 Android 的深色模式自动切换；设置 → 界面与显示 → 外观 里还有主题配色、字体、导航和 OLED 纯黑等选项。',
              style: textStyles.footnote2,
              color: colors.onSurfaceSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeModeOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeModeOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    return mx.MiuixCard(
      cornerRadius: 20,
      onPressed: onTap,
      colors: mx.MiuixCardColors(
        color: selected
            ? colors.tertiaryContainer
            : colors.surfaceContainerHighest,
        contentColor: selected
            ? colors.onTertiaryContainer
            : colors.onSurfaceContainer,
      ),
      insideMargin: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          Icon(
            icon,
            color: selected
                ? colors.onTertiaryContainer
                : colors.onSurfaceContainerVariant,
            size: 23,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                mx.MiuixText(
                  title,
                  style: textStyles.headline2,
                  color: selected
                      ? colors.onTertiaryContainer
                      : colors.onSurfaceContainer,
                ),
                const SizedBox(height: 2),
                mx.MiuixText(
                  subtitle,
                  style: textStyles.footnote1,
                  color: selected
                      ? colors.onTertiaryContainer
                      : colors.onSurfaceContainerVariant,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            selected
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            color: selected
                ? colors.onTertiaryContainer
                : colors.onSurfaceContainerVariant,
            size: 21,
          ),
        ],
      ),
    );
  }
}
