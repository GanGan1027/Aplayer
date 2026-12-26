import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 网易云音乐账号的轻量登录状态。
///
/// 登录可通过二维码（SPlayer-Next 同款 unikey / client/login 流程）、
/// 应用内 WebView 官方网页 Cookie 抓取或手动 Cookie 完成；登录成功后的
/// Cookie、昵称、头像与用户 ID 保存在本机，不上传任何凭据。
class NeteaseAuth extends ChangeNotifier {
  NeteaseAuth._();

  static final NeteaseAuth instance = NeteaseAuth._();

  static const MethodChannel _channel = MethodChannel(
    'com.md3music.md3music/netease_login',
  );
  static const String _cookieKey = 'netease_auth_cookie';
  static const String _nicknameKey = 'netease_auth_nickname';
  static const String _avatarKey = 'netease_auth_avatar';
  static const String _userIdKey = 'netease_auth_userid';

  static const String _desktopUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0 Safari/537.36';

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {
        'User-Agent': _desktopUa,
        'Referer': 'https://music.163.com/',
        'Origin': 'https://music.163.com',
        'Accept': 'application/json,text/plain,*/*',
      },
    ),
  );

  String? _cookie;
  String? _nickname;
  String? _avatarUrl;
  String? _userId;
  bool _loaded = false;

  bool get isLoaded => _loaded;
  String? get cookie => _cookie;
  String? get nickname => _nickname;
  String? get avatarUrl => _avatarUrl;
  String? get userId => _userId;

  /// 真实登录凭据以 MUSIC_U 为准；MUSIC_A 是网易云匿名访客票据，不算登录。
  bool get isLoggedIn {
    final value = _cookie;
    if (value == null || value.isEmpty) return false;
    return RegExp(r'(^|;\s*)MUSIC_U\s*=').hasMatch(value);
  }

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_cookieKey);
    _cookie = saved == null || saved.trim().isEmpty ? null : saved.trim();
    _nickname = _clean(prefs.getString(_nicknameKey));
    _avatarUrl = _clean(prefs.getString(_avatarKey));
    _userId = _clean(prefs.getString(_userIdKey));
    _loaded = true;
    notifyListeners();
  }

  /// 在登录 WebView 完成后调用：向原生侧读取当前 music.163.com Cookie。
  Future<bool> captureFromWebView() async {
    try {
      final cookies = await _channel.invokeMethod<String>('getCookies', {
        'url': 'https://music.163.com/',
      });
      final saved = await saveCookie(cookies ?? '');
      if (saved) await refreshProfile();
      return saved;
    } catch (_) {
      return false;
    }
  }

  /// 保存 Cookie（可选同时保存二维码返回的账号资料）。
  ///
  /// cookie 不是合法登录 Cookie 时不保存。扫码/网页登录成功后由页面调用；
  /// 现有调用方按旧签名调用仍然兼容。
  Future<bool> saveCookie(
    String raw, {
    String? nickname,
    String? avatarUrl,
    String? userId,
  }) async {
    final value = raw.trim();
    if (value.isEmpty || !RegExp(r'(^|;\s*)MUSIC_U\s*=').hasMatch(value)) {
      return false;
    }
    _cookie = value;
    _nickname = _clean(nickname);
    _avatarUrl = _clean(avatarUrl);
    _userId = _clean(userId);
    _loaded = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cookieKey, value);
    await _persistProfile(prefs);
    return true;
  }

  /// 用当前 Cookie 拉取账号资料；登录状态查询失败时不清除本地登录态。
  ///
  /// 网易云接口 `/api/w/nuser/account/get` 成功时会返回 `account`/`profile`
  /// 顶层字段；匿名账号或过期账号不视为资料刷新成功。
  Future<bool> refreshProfile() async {
    final cookie = _cookie?.trim();
    if (cookie == null || cookie.isEmpty) return false;
    try {
      final response = await _dio.get<String>(
        'https://music.163.com/api/w/nuser/account/get',
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          headers: {'Cookie': _cookieHeader()},
        ),
      );
      final status = response.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        debugPrint('[NeteaseAuth] profile HTTP $status');
        return false;
      }
      final decoded = jsonDecode(response.data ?? '');
      if (decoded is! Map) return false;
      final json = Map<String, dynamic>.from(decoded);
      final code = int.tryParse('${json['code'] ?? 200}') ?? 200;
      if (code != 200) {
        debugPrint('[NeteaseAuth] profile code=$code');
        return false;
      }
      final data = json['data'] is Map
          ? Map<String, dynamic>.from(json['data'] as Map)
          : const <String, dynamic>{};
      final account = json['account'] is Map
          ? Map<String, dynamic>.from(json['account'] as Map)
          : data['account'] is Map
          ? Map<String, dynamic>.from(data['account'] as Map)
          : const <String, dynamic>{};
      final profile = json['profile'] is Map
          ? Map<String, dynamic>.from(json['profile'] as Map)
          : data['profile'] is Map
          ? Map<String, dynamic>.from(data['profile'] as Map)
          : const <String, dynamic>{};
      if (account.isEmpty && profile.isEmpty) return false;
      final anonymous =
          account['anonimous'] == true ||
          account['anonymous'] == true ||
          account['anonimous'] == 1 ||
          account['anonymous'] == 1;
      final nickname = _clean(profile['nickname']?.toString());
      final uid = _clean((profile['userId'] ?? account['id'] ?? '').toString());
      if (anonymous || nickname == null || uid == null) {
        debugPrint(
          '[NeteaseAuth] profile not logged in anonymous=$anonymous '
          'nickname=$nickname uid=$uid',
        );
        return false;
      }
      _nickname = nickname;
      _avatarUrl = _clean(
        (profile['avatarUrl'] ?? profile['avatarImgId_str'] ?? '').toString(),
      );
      _userId = uid;
      final prefs = await SharedPreferences.getInstance();
      await _persistProfile(prefs);
      _loaded = true;
      notifyListeners();
      debugPrint('[NeteaseAuth] profile refreshed uid=$uid nickname=$nickname');
      return true;
    } catch (error) {
      debugPrint('[NeteaseAuth] profile refresh failed: $error');
      return false;
    }
  }

  Future<void> logout() async {
    _cookie = null;
    _nickname = null;
    _avatarUrl = null;
    _userId = null;
    _loaded = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cookieKey);
    await prefs.remove(_nicknameKey);
    await prefs.remove(_avatarKey);
    await prefs.remove(_userIdKey);
    try {
      await _channel.invokeMethod<void>('clearCookies');
    } catch (_) {
      // 原生侧不可用时仍清除本地保存状态。
    }
  }

  String _cookieHeader() {
    final cookie = _cookie?.trim();
    const base = 'os=pc; appver=2.9.7';
    return cookie == null || cookie.isEmpty ? base : '$base; $cookie';
  }

  Future<void> _persistProfile(SharedPreferences prefs) async {
    if (_nickname == null) {
      await prefs.remove(_nicknameKey);
    } else {
      await prefs.setString(_nicknameKey, _nickname!);
    }
    if (_avatarUrl == null) {
      await prefs.remove(_avatarKey);
    } else {
      await prefs.setString(_avatarKey, _avatarUrl!);
    }
    if (_userId == null) {
      await prefs.remove(_userIdKey);
    } else {
      await prefs.setString(_userIdKey, _userId!);
    }
  }

  static String? _clean(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? null : text;
  }
}
