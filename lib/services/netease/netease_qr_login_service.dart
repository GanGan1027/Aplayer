import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// 网易云二维码登录会话。
class NeteaseQrSession {
  final String key;
  final String content;

  const NeteaseQrSession({required this.key, required this.content});
}

/// 网易云二维码轮询状态。
class NeteaseQrCheck {
  final int code;
  final String message;
  final String? cookie;
  final String? nickname;
  final String? avatarUrl;

  const NeteaseQrCheck({
    required this.code,
    required this.message,
    this.cookie,
    this.nickname,
    this.avatarUrl,
  });
}

/// 网易云二维码登录服务。
///
/// 流程与 SPlayer-Next 一致：
/// `GET /api/login/qrcode/unikey?type=3` 取 unikey →
/// 二维码内容 `https://music.163.com/login?codekey=<key>` →
/// 每 1.5 秒查询 `/api/login/qrcode/client/login`：
/// 800 已过期 / 801 待扫码 / 802 待确认 / 803 成功（Set-Cookie 含 MUSIC_U）。
/// 失败时保留 `lastError` 供页面提示，不吞掉异常。
class NeteaseQrLoginService {
  NeteaseQrLoginService._();

  static final NeteaseQrLoginService instance = NeteaseQrLoginService._();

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

  final Map<String, String> _sessionCookies = {};

  /// 生成二维码会话。
  ///
  /// 直接调用网易云公开的 unikey 接口；返回的 key 只用于本次二维码，
  /// 内容使用官方扫码登录页 `music.163.com/login?codekey=<key>`。
  Future<NeteaseQrSession> create() async {
    _sessionCookies.clear();
    final response = await _dio.get<String>(
      'https://music.163.com/api/login/qrcode/unikey',
      queryParameters: const {'type': 3},
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
        headers: {'Cookie': _cookieHeader()},
      ),
    );
    _captureSetCookies(response);
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw StateError('网易云登录二维码请求失败（HTTP $status）');
    }
    final decoded = jsonDecode(response.data ?? '');
    if (decoded is! Map) {
      throw const FormatException('网易云二维码响应格式异常');
    }
    final json = Map<String, dynamic>.from(decoded);
    final code = int.tryParse('${json['code'] ?? ''}') ?? 0;
    final data = json['data'];
    final unikey =
        (json['unikey'] ?? (data is Map ? data['unikey'] : null) ?? '')
            .toString()
            .trim();
    if (code != 200 || unikey.isEmpty) {
      throw StateError('网易云二维码生成失败（code=$code）');
    }
    final content = 'https://music.163.com/login?codekey=$unikey';
    debugPrint('[NeteaseLogin] qr key created unikey=$unikey');
    return NeteaseQrSession(key: unikey, content: content);
  }

  /// 查询二维码状态（801 等待扫码、802 已扫码待确认、803 成功、800 过期）。
  Future<NeteaseQrCheck> check(String key) async {
    final response = await _dio.get<String>(
      'https://music.163.com/api/login/qrcode/client/login',
      queryParameters: {'key': key, 'type': 3},
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
        headers: {'Cookie': _cookieHeader()},
      ),
    );
    _captureSetCookies(response);
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw StateError('网易云二维码状态查询失败（HTTP $status）');
    }
    final decoded = jsonDecode(response.data ?? '');
    if (decoded is! Map) {
      throw const FormatException('网易云二维码状态响应格式异常');
    }
    final json = Map<String, dynamic>.from(decoded);
    final code = int.tryParse('${json['code'] ?? '801'}') ?? 801;
    final message = (json['message'] ?? json['msg'] ?? '').toString();
    final data = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : const <String, dynamic>{};
    final bodyCookie = json['cookie'];
    if (bodyCookie is String && bodyCookie.trim().isNotEmpty) {
      _parseCookiePairs(bodyCookie, _sessionCookies);
    }
    final nickname =
        (json['nickname'] ??
                json['nickName'] ??
                data['nickname'] ??
                data['nickName'] ??
                '')
            .toString()
            .trim();
    final avatarUrl = (json['avatarUrl'] ?? data['avatarUrl'] ?? data['avatar'])
        ?.toString()
        .trim();
    String? cookie;
    if (code == 803 && _sessionCookies.isNotEmpty) {
      cookie = _sessionCookies.entries
          .where((entry) => entry.value.isNotEmpty)
          .map((entry) => '${entry.key}=${entry.value}')
          .join('; ');
    }
    debugPrint(
      '[NeteaseLogin] qr check code=$code message=$message '
      'nickname=$nickname hasCookie=${cookie != null}',
    );
    return NeteaseQrCheck(
      code: code,
      message: message,
      cookie: cookie,
      nickname: nickname.isEmpty ? null : nickname,
      avatarUrl: avatarUrl,
    );
  }

  String _cookieHeader() {
    final pairs = <String>['os=pc', 'appver=2.9.7'];
    for (final entry in _sessionCookies.entries) {
      pairs.add('${entry.key}=${entry.value}');
    }
    return pairs.join('; ');
  }

  /// 抓取 Dio 响应里的 `Set-Cookie` 头，保留 `name=value` 对。
  void _captureSetCookies(Response<dynamic> response) {
    final Object? raw = response.headers['set-cookie'];
    if (raw == null) return;
    final lines = <String>[];
    if (raw is Iterable<Object?>) {
      for (final item in raw) {
        if (item != null) lines.add(item.toString());
      }
    } else {
      lines.add(raw.toString());
    }
    for (final line in lines) {
      final first = line.split(';').first.trim();
      final eq = first.indexOf('=');
      if (eq <= 0) continue;
      _sessionCookies[first.substring(0, eq).trim()] = first
          .substring(eq + 1)
          .trim();
    }
  }

  void _parseCookiePairs(String raw, Map<String, String> target) {
    const attributeNames = {
      'path',
      'domain',
      'expires',
      'max-age',
      'httponly',
      'secure',
      'samesite',
    };
    for (final part in raw.split(';')) {
      final pair = part.trim();
      final eq = pair.indexOf('=');
      if (eq <= 0) continue;
      final name = pair.substring(0, eq).trim();
      if (attributeNames.contains(name.toLowerCase())) continue;
      target[name] = pair.substring(eq + 1).trim();
    }
  }
}
