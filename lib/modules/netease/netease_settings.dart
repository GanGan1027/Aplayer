import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:material_ui/material_ui.dart';

import '../../services/netease/netease_auth.dart';
import '../lx/lx_miuix_ui.dart';
import '../settings/settings_page.dart';
import 'netease_qr_login_page.dart';

/// 在设置页注册「网易云音乐」分类（登录入口）。
void registerNeteaseSettingsIntegration() {
  const categoryTitle = '网易云音乐';
  final categories = SettingsPage.extraCategories ?? [];
  if (categories.every((item) => item.$1 != categoryTitle)) {
    SettingsPage.extraCategories = [
      ...categories,
      (
        categoryTitle,
        Icons.cloud_circle_outlined,
        (ColorScheme colorScheme) => const NeteaseAccountPanel(),
      ),
    ];
  }

  final entries = SettingsPage.extraSearchIndexEntries ?? [];
  const extraEntries = <({String label, String category, String aliases})>[
    (label: '网易云音乐', category: categoryTitle, aliases: '网易云 登录 netease 账号'),
    (label: '网易云登录', category: categoryTitle, aliases: '网易云音乐 登录 账号 netease'),
  ];
  final merged = [...entries];
  for (final entry in extraEntries) {
    if (merged.every((item) => item.label != entry.label)) {
      merged.add(entry);
    }
  }
  SettingsPage.extraSearchIndexEntries = merged;
}

class NeteaseAccountPanel extends StatelessWidget {
  const NeteaseAccountPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = mx.MiuixTheme.of(context).colors;
    final textStyles = mx.MiuixTheme.of(context).textStyles;
    return ListenableBuilder(
      listenable: NeteaseAuth.instance,
      builder: (context, _) {
        final auth = NeteaseAuth.instance;
        final loggedIn = auth.isLoggedIn;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              mx.MiuixCard(
                cornerRadius: 24,
                colors: mx.MiuixCardColors(
                  color: colors.surfaceContainer,
                  contentColor: colors.onSurfaceContainer,
                ),
                insideMargin: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        Icons.cloud_circle_outlined,
                        color: colors.onPrimaryContainer,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          mx.MiuixText(
                            '网易云音乐账号',
                            style: textStyles.title3,
                            color: colors.onSurfaceContainer,
                          ),
                          const SizedBox(height: 3),
                          mx.MiuixText(
                            loggedIn ? '已登录网易云音乐' : '未登录 · 可登录后保存账号状态',
                            style: textStyles.footnote1,
                            color: colors.onSurfaceContainerVariant,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      loggedIn
                          ? Icons.check_circle_rounded
                          : Icons.login_rounded,
                      color: loggedIn
                          ? colors.primary
                          : colors.onSurfaceContainerVariant,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              LxMiuixButton(
                label: loggedIn ? '退出网易云音乐登录' : '登录网易云音乐',
                icon: loggedIn
                    ? Icons.logout_rounded
                    : Icons.cloud_download_outlined,
                primary: !loggedIn,
                expanded: true,
                onPressed: loggedIn
                    ? () async {
                        await auth.logout();
                        if (!context.mounted) return;
                        showLxMiuixMessage(context, '已退出网易云音乐');
                      }
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const NeteaseQrLoginPage(),
                        ),
                      ),
              ),
              const SizedBox(height: 12),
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
                        '登录在网易云音乐官方网页内完成，登录状态仅保存在本机；退出登录会清除本地保存的凭证。不会上传或分享你的账号信息。',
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
      },
    );
  }
}
