import 'dart:convert';

import 'package:dio/dio.dart';

import 'netease_auth.dart';

class NeteaseComment {
  final String id;
  final String username;
  final String? avatarUrl;
  final String content;
  final int timeMs;
  final int likedCount;
  final bool isHot;

  const NeteaseComment({
    required this.id,
    required this.username,
    this.avatarUrl,
    required this.content,
    required this.timeMs,
    this.likedCount = 0,
    this.isHot = false,
  });

  DateTime get time => DateTime.fromMillisecondsSinceEpoch(timeMs);

  NeteaseComment copyWith({bool? isHot}) => NeteaseComment(
    id: id,
    username: username,
    avatarUrl: avatarUrl,
    content: content,
    timeMs: timeMs,
    likedCount: likedCount,
    isHot: isHot ?? this.isHot,
  );
}

class NeteaseCommentsPage {
  final List<NeteaseComment> comments;
  final List<NeteaseComment> hotComments;
  final int total;
  final bool hasMore;
  final int fetched;

  const NeteaseCommentsPage({
    required this.comments,
    required this.hotComments,
    required this.total,
    required this.hasMore,
    required this.fetched,
  });
}

/// 网易云音乐公开评论接口。
///
/// 参考 SPlayer-Next：歌曲评论使用
/// `/api/v1/resource/comments/R_SO_4_<songId>`，返回 `hotComments` + `comments`。
class NeteaseCommentsService {
  NeteaseCommentsService._();

  static final NeteaseCommentsService instance = NeteaseCommentsService._();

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
        'Cookie': 'os=pc; appver=2.9.7',
        'Accept': 'application/json,text/plain,*/*',
      },
    ),
  );

  Future<NeteaseCommentsPage> fetchComments(
    String songId, {
    int limit = 20,
    int offset = 0,
    String? cookie,
  }) async {
    final id = songId.trim();
    if (id.isEmpty) {
      return const NeteaseCommentsPage(
        comments: [],
        hotComments: [],
        total: 0,
        hasMore: false,
        fetched: 0,
      );
    }
    final uri = Uri.https(
      'music.163.com',
      '/api/v1/resource/comments/R_SO_4_$id',
      {'limit': '$limit', 'offset': '$offset'},
    );
    final authCookie = (cookie ?? NeteaseAuth.instance.cookie ?? '').trim();
    final cookieHeader = authCookie.isEmpty
        ? null
        : 'os=pc; appver=2.9.7; $authCookie';
    final response = await _dio.get<String>(
      uri.toString(),
      options: Options(
        responseType: ResponseType.plain,
        validateStatus: (_) => true,
        headers: cookieHeader == null ? null : {'Cookie': cookieHeader},
      ),
    );
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw StateError('网易云评论请求失败（HTTP $status）');
    }
    final decoded = jsonDecode(response.data ?? '');
    if (decoded is! Map) {
      throw const FormatException('网易云评论响应格式异常');
    }
    final json = Map<String, dynamic>.from(decoded);
    final code = json['code'];
    if (code != 200) {
      throw StateError('网易云评论加载失败（code=$code）');
    }
    final comments = _parseList(json['comments'], isHot: false);
    final hotComments = _parseList(json['hotComments'], isHot: true);
    final total = (json['total'] is num)
        ? (json['total'] as num).toInt()
        : comments.length;
    final more = json['more'];
    final hasMore = more is bool ? more : offset + comments.length < total;
    return NeteaseCommentsPage(
      comments: comments,
      hotComments: hotComments,
      total: total,
      hasMore: hasMore,
      fetched: comments.length,
    );
  }

  List<NeteaseComment> _parseList(Object? raw, {required bool isHot}) {
    if (raw is! List) return const [];
    final result = <NeteaseComment>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final user = map['user'] is Map
          ? Map<String, dynamic>.from(map['user'] as Map)
          : const <String, dynamic>{};
      final id = (map['commentId'] ?? map['id'] ?? '').toString();
      final content = (map['content'] ?? '').toString();
      if (id.isEmpty || content.trim().isEmpty) continue;
      result.add(
        NeteaseComment(
          id: id,
          username: (user['nickname'] ?? '网易云音乐用户').toString(),
          avatarUrl: _normalizeAvatar(user['avatarUrl']?.toString()),
          content: content,
          timeMs: map['time'] is num
              ? (map['time'] as num).toInt()
              : int.tryParse('${map['time'] ?? 0}') ?? 0,
          likedCount: map['likedCount'] is num
              ? (map['likedCount'] as num).toInt()
              : 0,
          isHot: isHot,
        ),
      );
    }
    return result;
  }

  String? _normalizeAvatar(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    var url = raw.trim();
    if (url.startsWith('http://')) {
      url = 'https://${url.substring(7)}';
    }
    if (!url.contains('param=')) {
      url = '$url${url.contains('?') ? '&' : '?'}param=80y80';
    }
    return url;
  }
}
