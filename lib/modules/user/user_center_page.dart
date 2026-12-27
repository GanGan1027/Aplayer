import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/app_toast.dart';
import '../../services/netease/netease_auth.dart';
import '../../widgets/frosted_glass.dart';
import '../netease/netease_launchpad_pages.dart';
import '../netease/netease_login_page.dart';
import '../netease/netease_qr_login_page.dart';
import '../settings/settings_page.dart';
import 'listen_stats_page.dart';

/// “我的”页：网易云账号与本地设置入口。
///
/// 不再依赖第三方音乐账号；登录、网易云内容入口、本地统计与设置都在这里。
class UserCenterPage extends StatefulWidget {
  const UserCenterPage({super.key});

  @override
  State<UserCenterPage> createState() => _UserCenterPageState();
}

class _UserCenterPageState extends State<UserCenterPage> {
  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _refreshProfile() async {
    final ok = await NeteaseAuth.instance.refreshProfile();
    if (!mounted) return;
    showToast(ok ? '网易云账号资料已刷新' : '账号资料刷新失败，请稍后重试');
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('退出网易云音乐'),
        content: const Text('确定要退出当前网易云音乐账号吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await NeteaseAuth.instance.logout();
    if (!mounted) return;
    showToast('已退出网易云音乐');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的'),
        actions: [
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings),
            onPressed: () => _open(const SettingsPage()),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: NeteaseAuth.instance,
        builder: (context, _) {
          final auth = NeteaseAuth.instance;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              32 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              _glass(
                radius: 24,
                tint: colors.surfaceContainer,
                child: _buildAccountCard(auth, colors, textTheme),
              ),
              const SizedBox(height: 20),
              Text(
                '我的音乐',
                style: textTheme.labelLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              _entry(
                icon: Icons.favorite_rounded,
                title: '我喜欢的音乐',
                subtitle: '网易云音乐账号的红心歌单',
                onTap: () => _open(const NeteaseLikedSongsPage()),
              ),
              _entry(
                icon: Icons.wb_sunny_outlined,
                title: '每日推荐',
                subtitle: '网易云每日推荐歌曲',
                onTap: () => _open(const NeteaseDailySongsPage()),
              ),
              _entry(
                icon: Icons.radio_rounded,
                title: '私人 FM',
                subtitle: '网易云个性化电台',
                onTap: () => _open(const NeteasePersonalFmPage()),
              ),
              const SizedBox(height: 20),
              Text(
                '本机',
                style: textTheme.labelLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              _entry(
                icon: Icons.insights_rounded,
                title: '听歌统计',
                subtitle: '本地播放记录的趋势、习惯与统计',
                onTap: () => _open(const ListenStatsPage()),
              ),
              _entry(
                icon: Icons.settings_outlined,
                title: '设置',
                subtitle: '播放、音源、外观与本机数据',
                onTap: () => _open(const SettingsPage()),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _glass({
    required Widget child,
    required double radius,
    required Color tint,
  }) {
    final bool hasPageGlass = PageGlassScope.of(context);
    final bool hasBackgroundImage =
        Theme.of(context).scaffoldBackgroundColor == Colors.transparent;
    return FrostedGlass(
      borderRadius: BorderRadius.circular(radius),
      tintColor: tint,
      tintAlpha: 0.48,
      blurRadius: (!hasPageGlass && hasBackgroundImage) ? 24 : 0,
      child: child,
    );
  }

  Widget _buildAccountCard(
    NeteaseAuth auth,
    ColorScheme colors,
    TextTheme textTheme,
  ) {
    if (!auth.isLoggedIn) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '登录网易云音乐',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '登录后可查看我喜欢的音乐、每日推荐、私人 FM 和账号歌单。',
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: () => _open(const NeteaseQrLoginPage()),
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('扫码登录'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _open(const NeteaseLoginPage()),
                  icon: const Icon(Icons.language_rounded),
                  label: const Text('网页 / Cookie 登录'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final avatarUrl = auth.avatarUrl;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          ClipOval(
            child: Container(
              width: 84,
              height: 84,
              color: colors.primaryContainer,
              child: avatarUrl == null || avatarUrl.isEmpty
                  ? Icon(
                      Icons.person_rounded,
                      size: 42,
                      color: colors.onPrimaryContainer,
                    )
                  : CachedNetworkImage(
                      imageUrl: avatarUrl.replaceFirst(
                        RegExp(r'^http://'),
                        'https://',
                      ),
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => Icon(
                        Icons.person_rounded,
                        size: 42,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            auth.nickname ?? '网易云音乐用户',
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            auth.userId == null ? '网易云音乐账号' : '网易云 ID：${auth.userId}',
            style: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _refreshProfile,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('刷新资料'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('退出登录'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _entry({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _glass(
        radius: 12,
        tint: colors.surfaceContainerLow,
        child: Card(
          elevation: 0,
          color: Colors.transparent,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: Icon(icon, color: colors.primary),
            title: Text(title),
            subtitle: Text(subtitle),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onTap,
          ),
        ),
      ),
    );
  }
}
