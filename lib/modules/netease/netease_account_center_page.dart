import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart'
    hide RoundedPolygon, CornerRounding;

import '../../core/layout/page_layout.dart';
import '../../core/utils/app_toast.dart';
import '../../services/netease/netease_auth.dart';
import '../../widgets/glass/glass_dialog.dart';
import '../settings/settings_page.dart';

/// “我的”页在网易云账号登录后的账号中心。
///
/// 菜单栏的登录入口已切换为网易云扫码/网页/Cookie 登录；该页面显示网易云
/// 账号的昵称、头像、用户 ID，并提供刷新资料与退出登录。
class NeteaseAccountCenterPage extends StatefulWidget {
  const NeteaseAccountCenterPage({super.key});

  @override
  State<NeteaseAccountCenterPage> createState() =>
      _NeteaseAccountCenterPageState();
}

class _NeteaseAccountCenterPageState extends State<NeteaseAccountCenterPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = NeteaseAuth.instance;
      if (auth.isLoggedIn &&
          (auth.nickname == null ||
              auth.avatarUrl == null ||
              auth.userId == null)) {
        unawaited(auth.refreshProfile());
      }
    });
  }

  Future<void> _refreshProfile() async {
    final ok = await NeteaseAuth.instance.refreshProfile();
    if (!mounted) return;
    showToast(ok ? '网易云账号资料已刷新' : '账号资料刷新失败，请稍后重试');
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showGlassConfirmDialog(
      context: context,
      title: '退出网易云音乐',
      content: '确定要退出当前网易云音乐账号吗？',
      confirmText: '退出',
      filled: false,
    );
    if (confirmed != true || !mounted) return;
    await NeteaseAuth.instance.logout();
    if (!mounted) return;
    showToast('已退出网易云音乐');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NeteaseAuth.instance,
      builder: (context, _) {
        final auth = NeteaseAuth.instance;
        if (!auth.isLoggedIn) return const SizedBox.shrink();
        final colors = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;
        final screenWidth = MediaQuery.sizeOf(context).width;
        final contentWidth = ContentWidth.resolveWidth(context, screenWidth);
        final sideInset = screenWidth > contentWidth
            ? (screenWidth - contentWidth) / 2
            : 0.0;
        final nickname = auth.nickname ?? '网易云音乐用户';
        final userId = auth.userId;
        final rawAvatar = auth.avatarUrl;
        final avatarUrl = rawAvatar == null || rawAvatar.isEmpty
            ? null
            : rawAvatar.replaceFirst(RegExp(r'^http://'), 'https://');
        final avatarFallback = Icon(
          Icons.person_rounded,
          size: 44,
          color: colors.onPrimaryContainer,
        );

        return Scaffold(
          appBar: AppBar(
            title: const Text('我的'),
            actions: [
              IconButton(
                tooltip: '设置',
                icon: const Icon(Icons.settings),
                onPressed: () => Navigator.of(
                  context,
                  rootNavigator: true,
                ).push(MaterialPageRoute(builder: (_) => const SettingsPage())),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(
              16 + sideInset,
              20,
              16 + sideInset,
              32 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  children: [
                    ClipOval(
                      child: Container(
                        width: 88,
                        height: 88,
                        color: colors.primaryContainer,
                        child: avatarUrl == null
                            ? avatarFallback
                            : CachedNetworkImage(
                                imageUrl: avatarUrl,
                                width: 88,
                                height: 88,
                                fit: BoxFit.cover,
                                placeholder: (_, _) => avatarFallback,
                                errorWidget: (_, _, _) => avatarFallback,
                              ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      nickname,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      userId == null ? '网易云音乐账号' : '网易云音乐 ID：$userId',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _refreshProfile,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('刷新资料'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _confirmLogout,
                            icon: const Icon(Icons.logout_rounded),
                            label: const Text('退出登录'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '当前“我的”页使用网易云音乐账号。登录 Cookie 保存在本机，'
                        '并用于网易云搜索、歌词和评论请求。',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.5,
                        ),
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
