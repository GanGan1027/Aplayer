import 'dart:async';

import 'package:material_ui/material_ui.dart'
    hide RoundedPolygon, CornerRounding;
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/layout/page_layout.dart';
import '../../core/utils/app_text_context_menu.dart';
import '../../core/utils/app_toast.dart';
import '../../services/netease/netease_auth.dart';
import '../../services/netease/netease_qr_login_service.dart';
import 'netease_login_page.dart';

/// SPlayer-Next 风格的网易云音乐登录页。
///
/// 主路径是网易云官方二维码登录：扫描二维码 → 轮询 800/801/802/803 →
/// 成功后保存 Cookie 并刷新账号资料。辅以官方网页登录和手动 Cookie 两种方式。
class NeteaseQrLoginPage extends StatefulWidget {
  const NeteaseQrLoginPage({super.key});

  @override
  State<NeteaseQrLoginPage> createState() => _NeteaseQrLoginPageState();
}

class _NeteaseQrLoginPageState extends State<NeteaseQrLoginPage> {
  final NeteaseQrLoginService _service = NeteaseQrLoginService.instance;

  Timer? _pollTimer;
  int _generation = 0;
  bool _polling = false;
  bool _refreshing = false;
  bool _finishing = false;
  NeteaseQrSession? _session;
  String _status = '正在生成二维码…';
  String? _nickname;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refreshQr());
    });
  }

  @override
  void dispose() {
    _generation++;
    _pollTimer?.cancel();
    _pollTimer = null;
    super.dispose();
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _startPolling(int generation) {
    _stopPolling();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      unawaited(_poll(generation));
    });
    unawaited(_poll(generation));
  }

  Future<void> _refreshQr() async {
    if (_refreshing) return;
    _refreshing = true;
    _stopPolling();
    _polling = false;
    final generation = ++_generation;
    if (mounted) {
      setState(() {
        _session = null;
        _nickname = null;
        _status = '正在生成二维码…';
      });
    }
    try {
      final session = await _service.create();
      if (!mounted || generation != _generation || _finishing) return;
      setState(() {
        _session = session;
        _status = '请使用网易云音乐 App 扫码登录';
      });
      _startPolling(generation);
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() => _status = '二维码生成失败，请点击刷新重试');
      debugPrint('[NeteaseLogin] create qr failed: $error');
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _poll(int generation) async {
    if (!mounted || generation != _generation || _polling || _finishing) {
      return;
    }
    final session = _session;
    if (session == null) return;
    _polling = true;
    try {
      final check = await _service.check(session.key);
      if (!mounted || generation != _generation || _finishing) return;
      switch (check.code) {
        case 800:
          _stopPolling();
          setState(() => _status = '二维码已过期，正在刷新…');
          await Future<void>.delayed(const Duration(milliseconds: 500));
          if (mounted && generation == _generation) {
            await _refreshQr();
          }
          break;
        case 802:
          setState(() {
            _nickname = check.nickname ?? _nickname;
            _status = check.nickname == null
                ? '已扫码，请在网易云音乐 App 中确认登录'
                : '已扫码：${check.nickname}，请在 App 中确认登录';
          });
          break;
        case 803:
          _finishing = true;
          _stopPolling();
          await _finishLogin(check);
          break;
        case 801:
          final waiting = _nickname == null
              ? '请使用网易云音乐 App 扫码登录'
              : '已扫码：$_nickname，请在 App 中确认登录';
          if (_status != waiting) {
            setState(() => _status = waiting);
          }
          break;
        default:
          final message = check.message.isEmpty ? '等待扫码登录…' : check.message;
          if (_status != message) {
            setState(() => _status = message);
          }
          break;
      }
    } catch (error) {
      debugPrint('[NeteaseLogin] poll failed: $error');
    } finally {
      _polling = false;
    }
  }

  Future<void> _finishLogin(NeteaseQrCheck check) async {
    final cookie = check.cookie?.trim();
    if (cookie == null || cookie.isEmpty) {
      await _recover('登录成功但未获取到登录 Cookie，正在刷新二维码…');
      return;
    }
    final saved = await NeteaseAuth.instance.saveCookie(
      cookie,
      nickname: check.nickname,
      avatarUrl: check.avatarUrl,
    );
    if (!saved) {
      await _recover('登录 Cookie 不完整（缺少 MUSIC_U），正在刷新二维码…');
      return;
    }
    unawaited(NeteaseAuth.instance.refreshProfile());
    if (!mounted) return;
    showToast('网易云音乐登录成功');
    Navigator.of(context).pop(true);
  }

  Future<void> _recover(String message) async {
    _finishing = false;
    _stopPolling();
    if (mounted) setState(() => _status = message);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (mounted) await _refreshQr();
  }

  Future<void> _openWebLogin() async {
    _stopPolling();
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const NeteaseLoginPage()),
    );
    if (!mounted) return;
    if (result == true) {
      showToast('网易云音乐登录成功');
      Navigator.of(context).pop(true);
      return;
    }
    if (_session != null) _startPolling(_generation);
  }

  Future<void> _openManualCookie() async {
    _stopPolling();
    final controller = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('手动输入 Cookie'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('从浏览器登录 music.163.com 后复制完整 Cookie，必须包含 MUSIC_U。'),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  contextMenuBuilder: buildAppTextContextMenu,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'MUSIC_U=...; __csrf=...',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('保存并登录'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted) return;
    if (raw == null || raw.isEmpty) {
      if (_session != null) _startPolling(_generation);
      return;
    }
    final auth = NeteaseAuth.instance;
    final saved = await auth.saveCookie(raw);
    if (!mounted) return;
    if (!saved) {
      showToast('Cookie 中需要包含 MUSIC_U');
      if (_session != null) _startPolling(_generation);
      return;
    }
    final profileOk = await auth.refreshProfile();
    if (!mounted) return;
    showToast(profileOk ? '网易云音乐登录成功' : 'Cookie 已保存，账号资料获取失败');
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final session = _session;
    return Scaffold(
      appBar: AppBar(
        title: const Text('登录网易云音乐'),
        leading: IconButton(
          tooltip: '返回',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: ContentWidth(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '使用网易云音乐 App 扫码登录',
                  style: textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  '二维码由网易云官方扫码登录接口生成',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                Container(
                  width: 224,
                  height: 224,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: colors.outline.withValues(alpha: 0.35),
                    ),
                  ),
                  child: session == null
                      ? const Center(child: CircularProgressIndicator())
                      : QrImageView(
                          data: session.content,
                          version: QrVersions.auto,
                          size: 196,
                          backgroundColor: Colors.white,
                          semanticsLabel: '网易云音乐登录二维码',
                        ),
                ),
                const SizedBox(height: 14),
                Text(
                  _status,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _refreshing ? null : _refreshQr,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('刷新二维码'),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: _openWebLogin,
                      icon: const Icon(Icons.language_rounded),
                      label: const Text('网页登录'),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: _openManualCookie,
                      icon: const Icon(Icons.key_rounded),
                      label: const Text('手动输入 Cookie'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '也可以打开网易云音乐官方网页登录，或粘贴网页 Cookie。'
                  '登录状态仅保存在本机。',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
