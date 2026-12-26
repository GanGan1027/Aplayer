import 'package:material_ui/material_ui.dart';

import 'lx_hub_panel.dart';
import 'lx_source_import_panel.dart';
import '../settings/settings_page.dart';

/// 把歌单导入、自定义音源与聚合搜索扩展挂到现有设置页的扩展点上。
///
/// `SettingsPage.extraCategories` 是项目预留的宿主扩展口，不修改设置页本体，
/// 避免与上游设置项演进相互冲突。
void registerLxSettingsIntegration() {
  const categoryTitle = 'LX歌单导入';
  const sourceCategoryTitle = '音源导入';
  final categories = SettingsPage.extraCategories ?? [];
  final nextCategories = [...categories];
  if (nextCategories.every((item) => item.$1 != categoryTitle)) {
    nextCategories.add((
      categoryTitle,
      Icons.library_music_outlined,
      (ColorScheme colorScheme) => const LxHubPanel(),
    ));
  }
  if (nextCategories.every((item) => item.$1 != sourceCategoryTitle)) {
    nextCategories.add((
      sourceCategoryTitle,
      Icons.extension_outlined,
      (ColorScheme colorScheme) => const LxSourceImportPanel(),
    ));
  }
  SettingsPage.extraCategories = nextCategories;

  final entries = SettingsPage.extraSearchIndexEntries ?? [];
  const extraEntries = [
    (label: '聚合搜索', category: categoryTitle, aliases: '聚合搜索 多平台 酷我 QQ 网易云 咪咕'),
    (
      label: '自定义音源',
      category: sourceCategoryTitle,
      aliases: '音源 导入 JS 脚本 自定义 source',
    ),
    (label: '音源导入', category: sourceCategoryTitle, aliases: '音源 导入 自定义源 设置'),
    (label: '使用教程', category: sourceCategoryTitle, aliases: '使用教程 教程 音源 导入 步骤'),
    (label: '歌单', category: categoryTitle, aliases: '歌单 lxmc 加密歌单 导入 导出'),
    (
      label: 'LX歌单导入',
      category: categoryTitle,
      aliases: '歌单 lxmc 导入 json 文件 本地',
    ),
  ];
  // 覆盖同 label 的老条目（例如「自定义音源」从 LX歌单导入 迁移到 音源导入）。
  final extraLabels = extraEntries.map((e) => e.label).toSet();
  final merged = entries
      .where((item) => !extraLabels.contains(item.label))
      .toList();
  merged.addAll(extraEntries);
  SettingsPage.extraSearchIndexEntries = merged;
}
