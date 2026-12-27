import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../data/models/song.dart';
import 'lx_models.dart';
import 'lx_music_mapper.dart';
import 'lx_source_repository.dart';

/// 在隐藏 WebView 中运行自定义音源，并把 `lx.request` 的网络请求
/// 转交给 Dart（Dio），以绕开浏览器跨域限制。
///
/// 一次只执行一个脚本/请求：脚本通过 `lx.on(lx.EVENT_NAMES.request, ...)`
/// 注册处理器，`__lxDispatch` 调用它并把 Promise 结果回传给 Dart。
class LxSourceEngine {
  LxSourceEngine._();

  static final LxSourceEngine instance = LxSourceEngine._();

  final LxSourceRepository _repository = LxSourceRepository.instance;
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 15),
      followRedirects: true,
      maxRedirects: 5,
    ),
  );

  WebViewController? _controller;
  Completer<void>? _runtimeReady;
  Completer<Map<String, dynamic>>? _initCompleter;
  String? _loadingScriptId;
  String? _loadedScriptId;
  LxSourceInitInfo? _loadedInfo;

  final Map<int, Completer<Object?>> _resultCompleters = {};
  int _requestSeq = 0;

  Future<void> _serial = Future<void>.value();

  bool get isAttached => _controller != null;

  /// Host 在拿到隐藏 WebView 的 controller 后调用一次。
  Future<void> bind(WebViewController controller) async {
    // 根 MaterialApp.builder 在启动期可能重建并产生第二个 1x1 宿主。
    // 只保留首个活动 WebView，避免后一次 bind 覆盖 runtimeReady 完成器。
    if (_controller != null) {
      debugPrint(
        '[LxSourceEngine] ignore extra host bind '
        '(${identityHashCode(controller)}), keeping '
        '${identityHashCode(_controller)}',
      );
      return;
    }
    _controller = controller;
    _loadedScriptId = null;
    _loadedInfo = null;
    final runtimeReady = Completer<void>();
    _runtimeReady = runtimeReady;

    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.addJavaScriptChannel(
      'LxBridge',
      onMessageReceived: _onMessage,
    );
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onPageFinished: (url) {
          debugPrint('[LxSourceEngine] page finished: $url');
          unawaited(_logRuntimeEnvironment(controller));
        },
        onWebResourceError: (error) => debugPrint(
          '[LxSourceEngine] web resource error: ${error.errorCode} ${error.description}',
        ),
      ),
    );
    try {
      await controller.loadFlutterAsset('assets/lx/runtime.html');
    } catch (error) {
      if (!runtimeReady.isCompleted) runtimeReady.completeError(error);
      return;
    }
    try {
      await runtimeReady.future.timeout(const Duration(seconds: 20));
      debugPrint('[LxSourceEngine] runtime ready');
    } catch (error) {
      debugPrint('[LxSourceEngine] runtime failed to become ready: $error');
      await _logRuntimeEnvironment(controller);
    }
  }

  Future<void> _logRuntimeEnvironment(WebViewController controller) async {
    try {
      final result = await controller.runJavaScriptReturningResult(
        "JSON.stringify({bridge:typeof LxBridge,lx:typeof lx,load:typeof __lxLoad,"
        "w:typeof window.__lxLoad,ready:document.readyState})",
      );
      debugPrint('[LxSourceEngine] env: $result');
    } catch (error) {
      debugPrint('[LxSourceEngine] env check failed: $error');
    }
  }

  Future<void> _waitRuntimeReady() async {
    final ready = _runtimeReady;
    if (ready == null) {
      throw const LxSourceException('音源运行环境尚未就绪');
    }
    try {
      await ready.future.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const LxSourceException('音源运行环境初始化超时');
    }
    if (!isAttached) {
      throw const LxSourceException('音源运行环境尚未绑定');
    }
  }

  void _onMessage(JavaScriptMessage message) {
    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(message.message);
      if (decoded is Map) data = Map<String, dynamic>.from(decoded);
    } catch (error) {
      debugPrint('[LxSourceEngine] invalid bridge message: $error');
      return;
    }
    if (data == null) return;
    final type = data['type']?.toString();
    switch (type) {
      case 'runtimeReady':
        final ready = _runtimeReady;
        if (ready != null && !ready.isCompleted) ready.complete();
        break;
      case 'init':
        if (data['scriptId']?.toString() == _loadingScriptId) {
          final completer = _initCompleter;
          if (completer != null && !completer.isCompleted) {
            final value = data['data'];
            completer.complete(
              value is Map
                  ? Map<String, dynamic>.from(value)
                  : <String, dynamic>{},
            );
          }
        }
        break;
      case 'initError':
        if (data['scriptId']?.toString() == _loadingScriptId) {
          final completer = _initCompleter;
          if (completer != null && !completer.isCompleted) {
            completer.completeError(
              LxSourceException((data['message'] ?? '音源脚本执行失败').toString()),
            );
          }
        }
        break;
      case 'result':
      case 'resultRaw':
        final requestId = _asInt(data['requestId']);
        final completer = _resultCompleters.remove(requestId);
        if (completer == null || completer.isCompleted) break;
        if (data['ok'] == true) {
          if (type == 'resultRaw') {
            try {
              completer.complete(
                jsonDecode((data['dataJson'] ?? 'null').toString()),
              );
            } catch (error) {
              completer.completeError(LxSourceException('音源返回了不可解析的结果：$error'));
            }
          } else {
            completer.complete(data['data']);
          }
        } else {
          completer.completeError(
            LxSourceException((data['error'] ?? '音源请求失败').toString()),
          );
        }
        break;
      case 'http':
        unawaited(_handleHttp(data));
        break;
      case 'log':
        final level = (data['level'] ?? 'log').toString().toUpperCase();
        debugPrint('[source:$level] ${data['message'] ?? ''}');
        break;
      case 'updateAlert':
        debugPrint(
          '[source update] ${data['log'] ?? ''} ${data['updateUrl'] ?? ''}',
        );
        break;
      default:
        break;
    }
  }

  Future<void> _handleHttp(Map<String, dynamic> message) async {
    final id = _asInt(message['id']);
    Map<String, dynamic> payload;
    try {
      payload = await _performHttp(message);
    } catch (error) {
      payload = {'ok': false, 'error': _httpErrorMessage(error)};
    }
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.runJavaScript(
        'window.__lxHttpResult($id, ${jsonEncode(payload)});',
      );
    } catch (error) {
      debugPrint('[LxSourceEngine] deliver http result failed: $error');
    }
  }

  Future<Map<String, dynamic>> _performHttp(
    Map<String, dynamic> message,
  ) async {
    final url = (message['url'] ?? '').toString();
    if (url.isEmpty) throw const FormatException('empty url');
    final options = message['options'] is Map
        ? Map<String, dynamic>.from(message['options'] as Map)
        : <String, dynamic>{};
    final method = (options['method'] ?? 'get').toString().toUpperCase();
    final headers = <String, dynamic>{};
    if (options['headers'] is Map) {
      (options['headers'] as Map).forEach((key, value) {
        if (value != null) {
          headers[key.toString()] = value is List
              ? value.map((e) => e.toString()).join(', ')
              : value.toString();
        }
      });
    }

    dynamic data;
    if (options['form'] is Map) {
      data = Map<String, dynamic>.from(options['form'] as Map);
      headers['content-type'] = Headers.formUrlEncodedContentType;
    } else if (options['formData'] is Map) {
      data = FormData.fromMap(
        Map<String, dynamic>.from(options['formData'] as Map),
      );
      headers.remove('content-type');
    } else if (options['body'] != null) {
      data = options['body'];
      if (data is Map || data is List) {
        headers['content-type'] ??= Headers.jsonContentType;
      }
    }

    final timeoutMs = ((options['timeout'] as num?)?.toInt() ?? 60000).clamp(
      1000,
      60000,
    );
    final response = await _dio.request<String>(
      url,
      data: data,
      options: Options(
        method: method,
        headers: headers,
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
        sendTimeout: Duration(milliseconds: timeoutMs),
        receiveTimeout: Duration(milliseconds: timeoutMs),
      ),
    );
    final raw = response.data?.toString() ?? '';
    dynamic parsed = raw;
    try {
      parsed = jsonDecode(raw);
    } catch (_) {
      // 保留原始文本。
    }
    return {
      'ok': true,
      'statusCode': response.statusCode ?? 0,
      'statusMessage': response.statusMessage ?? '',
      'headers': {
        for (final entry in response.headers.map.entries)
          entry.key: entry.value.join(', '),
      },
      'body': parsed,
      'raw': raw,
    };
  }

  String _httpErrorMessage(Object error) {
    if (error is DioException) {
      final response = error.response;
      if (response != null) return 'HTTP ${response.statusCode ?? ''}'.trim();
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          return '请求超时';
        case DioExceptionType.connectionError:
          return '网络连接失败';
        case DioExceptionType.badCertificate:
          return 'TLS 证书校验失败';
        default:
          return error.message ?? '网络请求失败';
      }
    }
    return error.toString();
  }

  /// 探测一个脚本：执行它并等待 `lx.send(inited, ...)`，返回能力表。
  Future<LxSourceInitInfo> probe({
    required String script,
    required LxSourceMetadata metadata,
    String scriptId = 'probe',
  }) {
    return _enqueue(() async {
      await _waitRuntimeReady();
      try {
        return await _loadScriptInternal(
          id: scriptId,
          script: script,
          metadata: metadata,
          force: true,
        );
      } catch (error) {
        throw _asSourceError(error);
      }
    });
  }

  /// 解析歌曲播放地址。会按仓库顺序尝试启用中、且支持该平台的音源脚本。
  /// 解析候选源顺序。
  ///
  /// 随包内置源里，当前 HYW 公益版接口更稳定；gdstudio 的公共 API 与
  /// helloworld 的部分上游接口已出现 503/403，放到后面避免每次起播先等超时。
  /// 用户自行导入的源优先于这些已知内置源。
  int _sourcePriority(LxSourceRecord record) {
    final file = record.fileName;
    if (file.startsWith('hyw_music_public')) return 1;
    if (file.startsWith('helloworld')) return 2;
    if (file.startsWith('gdstudio')) return 3;
    return 0;
  }

  Future<LxResolvedUrl> resolveMusicUrl(
    Song song, {
    required String preferredQuality,
  }) {
    final source = song.lxSource;
    final rawInfo = LxMusicMapper.musicInfoOf(song);
    if (source == null || rawInfo == null || source == 'local') {
      return Future.error(const LxSourceException('该歌曲不是可解析的在线歌曲'));
    }
    final rawMeta = rawInfo['meta'] is Map
        ? Map<String, dynamic>.from(rawInfo['meta'] as Map)
        : <String, dynamic>{};
    return _enqueue(() async {
      await _waitRuntimeReady();
      final candidates = List<LxSourceRecord>.of(
        await _repository.enabledForSource(source),
      );
      if (candidates.isEmpty) {
        throw LxSourceException(
          '未启用支持「${lxSourceLabel(source)}」的自定义音源，请先在音源管理中导入并启用',
        );
      }
      candidates.sort(
        (a, b) => _sourcePriority(a).compareTo(_sourcePriority(b)),
      );
      final qualityOrder = lxQualityFallbackOrder(preferredQuality);
      final availableQualities = rawMeta['_qualitys'] is Map
          ? (rawMeta['_qualitys'] as Map).keys.map((e) => e.toString()).toSet()
          : <String>{};
      final compatInfo = _compatMusicInfo(rawInfo);
      final errors = <String>[];

      for (final record in candidates) {
        try {
          final info = await _loadScriptInternal(
            id: record.id,
            script: await _repository.readScript(record),
            metadata: record.metadata,
          );
          final cap = info.sources[source];
          if (cap == null || !cap.providesMusicUrl) {
            errors.add('${record.metadata.name} 未声明 ${lxSourceLabel(source)}');
            continue;
          }
          final qualities = qualityOrder
              .where(cap.qualitys.contains)
              .where(
                (q) =>
                    availableQualities.isEmpty ||
                    availableQualities.contains(q),
              )
              .toList();
          if (qualities.isEmpty) {
            errors.add('${record.metadata.name} 不支持所需音质');
            continue;
          }
          for (final quality in qualities) {
            try {
              final result = await _dispatch(
                source: source,
                action: 'musicUrl',
                info: {'type': quality, 'musicInfo': compatInfo},
              );
              final url = (result is String ? result : '').trim();
              if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(url) ||
                  url.length > 4096) {
                throw const LxSourceException('音源返回的不是有效的 HTTP 播放地址');
              }
              return LxResolvedUrl(
                url: url,
                lxQuality: quality,
                appQuality: lxQualityToApp(quality),
              );
            } catch (error) {
              errors.add(
                '${record.metadata.name}($quality): ${_asSourceError(error).message}',
              );
            }
          }
        } catch (error) {
          errors.add(
            '${record.metadata.name}: ${_asSourceError(error).message}',
          );
        }
      }
      throw LxSourceException(
        '音源解析失败${errors.isEmpty ? '' : '：${errors.take(4).join('；')}'}',
      );
    });
  }

  Map<String, dynamic> _compatMusicInfo(Map<String, dynamic> raw) {
    final info = LxMusicMapper.normalizeMusicInfo(raw);
    final meta = info['meta'] is Map
        ? Map<String, dynamic>.from(info['meta'] as Map)
        : <String, dynamic>{};
    final source = (info['source'] ?? '').toString();
    final out = Map<String, dynamic>.from(info);
    // 同时提供 v2（meta.*）与 v1（顶层 songmid/hash/...）字段。
    // 官方移动版文档里的示例仍使用顶层 songmid，桌面版 v2 使用 meta.songId；
    // 双写能兼容两者。
    out['songmid'] = meta['songId'];
    out['songId'] = source == 'tx' ? meta['id'] : meta['songId'];
    out['albumName'] = meta['albumName'] ?? '';
    out['img'] = meta['picUrl'];
    out['albumId'] = meta['albumId'];
    out['types'] = meta['qualitys'];
    out['_types'] = meta['_qualitys'];
    if (source == 'tx') {
      out['strMediaMid'] = meta['strMediaMid'];
      out['albumMid'] = meta['albumMid'];
    } else if (source == 'mg') {
      out['copyrightId'] = meta['copyrightId'];
      out['lrcUrl'] = meta['lrcUrl'];
      out['mrcUrl'] = meta['mrcUrl'];
      out['trcUrl'] = meta['trcUrl'];
    }
    out['meta'] = meta;
    return out;
  }

  Future<LxSourceInitInfo> _loadScriptInternal({
    required String id,
    required String script,
    required LxSourceMetadata metadata,
    bool force = false,
  }) async {
    if (!force && _loadedScriptId == id && _loadedInfo != null) {
      return _loadedInfo!;
    }
    final controller = _controller;
    if (controller == null) {
      throw const LxSourceException('音源运行环境尚未就绪');
    }
    final initCompleter = Completer<Map<String, dynamic>>();
    _initCompleter = initCompleter;
    _loadingScriptId = id;
    _loadedScriptId = null;
    _loadedInfo = null;

    final metaJson = Map<String, dynamic>.from(metadata.toJson())
      ..['rawScript'] = script;
    try {
      await controller.runJavaScript(
        'window.__lxLoad(${jsonEncode(script)}, ${jsonEncode(jsonEncode(metaJson))}, ${jsonEncode(id)});',
      );
      final data = await initCompleter.future.timeout(
        const Duration(seconds: 15),
      );
      final info = LxSourceInitInfo.fromInitData(data);
      if (info.isEmpty) {
        throw const LxSourceException('音源初始化没有声明任何可用平台');
      }
      _loadedScriptId = id;
      _loadedInfo = info;
      return info;
    } on TimeoutException {
      throw const LxSourceException(
        '音源初始化超时：脚本未调用 lx.send(lx.EVENT_NAMES.inited, ...)',
      );
    } finally {
      if (identical(_initCompleter, initCompleter)) {
        _initCompleter = null;
      }
      if (_loadingScriptId == id) _loadingScriptId = null;
    }
  }

  Future<Object?> _dispatch({
    required String source,
    required String action,
    required Map<String, dynamic> info,
  }) async {
    final controller = _controller;
    if (controller == null) {
      throw const LxSourceException('音源运行环境尚未就绪');
    }
    final requestId = ++_requestSeq;
    final completer = Completer<Object?>();
    _resultCompleters[requestId] = completer;
    try {
      await controller.runJavaScript(
        'window.__lxDispatch(${jsonEncode({'requestId': requestId, 'source': source, 'action': action, 'info': info})});',
      );
      return await completer.future.timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw const LxSourceException('音源解析超时');
    } finally {
      _resultCompleters.remove(requestId);
    }
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _serial = _serial.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  LxSourceException _asSourceError(Object error) {
    if (error is LxSourceException) return error;
    return LxSourceException(error.toString());
  }

  int _asInt(Object? value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }
}
