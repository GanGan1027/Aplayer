import 'dart:math' as math;

import '../../data/models/song.dart';
import '../lx/lx_search_service.dart';

/// 一首网易云歌曲的匹配结果（来自公开搜索接口）。
class NeteaseTrackMatch {
  final String id;
  final String title;
  final String artist;
  final int durationMs;
  final String? artworkUri;

  const NeteaseTrackMatch({
    required this.id,
    required this.title,
    required this.artist,
    required this.durationMs,
    this.artworkUri,
  });
}

/// 把一首 App 内歌曲匹配到网易云曲目。
///
/// LX 网易云歌曲直接使用 `meta.songId`；其他平台歌曲用「歌名 + 歌手」搜索，
/// 并按歌名、歌手和时长挑选版本，避免《海阔天空》这类同时存在 4 分钟版、
/// Live 版和 5:24 原版时误中无关版本。
class NeteaseTrackMatcher {
  NeteaseTrackMatcher._();

  static const int _searchLimit = 20;

  /// 网易云 LX 歌曲的精确 ID；非网易云歌曲返回 null。
  static String? exactIdForSong(Song song) {
    if (song.lxSource != 'wy') return null;
    final meta = song.lxMusicInfo?['meta'];
    if (meta is Map) {
      final id = (meta['songId'] ?? '').toString().trim();
      if (id.isNotEmpty) return id;
    }
    final match = RegExp(r'(\d+)$').firstMatch(song.id);
    return match?.group(1);
  }

  /// 搜索网易云并选出最佳匹配。匹配不到或接口失败时返回 null。
  static Future<NeteaseTrackMatch?> findBest({
    required String title,
    String artist = '',
    int durationMs = 0,
  }) async {
    final query = [
      title.trim(),
      artist.trim(),
    ].where((e) => e.isNotEmpty).join(' ');
    if (query.isEmpty) return null;
    try {
      final results = await LxSearchService.instance.searchAll(
        query,
        sources: const ['wy'],
        limit: _searchLimit,
      );
      final songs = <Song>[for (final result in results) ...result.songs];
      return pickBest(
        songs,
        title: title,
        artist: artist,
        durationMs: durationMs,
      );
    } catch (_) {
      return null;
    }
  }

  /// 从候选列表挑选：先要求歌名、歌手匹配且时长在容差内；没有时长匹配时
  /// 退而选第一个歌名/歌手匹配的候选。
  static NeteaseTrackMatch? pickBest(
    Iterable<Song> songs, {
    required String title,
    String artist = '',
    int durationMs = 0,
  }) {
    final matches = <NeteaseTrackMatch>[];
    for (final song in songs) {
      if (song.lxSource != 'wy') continue;
      final id = exactIdForSong(song);
      if (id == null || id.isEmpty) continue;
      if (!_titleMatches(title, song.title)) continue;
      if (artist.trim().isNotEmpty && !_artistMatches(artist, song.artist)) {
        continue;
      }
      matches.add(
        NeteaseTrackMatch(
          id: id,
          title: song.title,
          artist: song.artist,
          durationMs: song.duration.inMilliseconds,
          artworkUri: song.artworkUri,
        ),
      );
    }
    if (matches.isEmpty) return null;
    if (durationMs > 0) {
      final tolerance = _durationTolerance(durationMs);
      for (final match in matches) {
        if (match.durationMs <= 0) continue;
        if ((match.durationMs - durationMs).abs() <= tolerance) return match;
      }
    }
    return matches.first;
  }

  static int _durationTolerance(int durationMs) =>
      math.max(10000, (durationMs * 0.05).round());

  static bool _titleMatches(String query, String candidate) {
    final q = _normalize(_titleCore(query));
    final c = _normalize(_titleCore(candidate));
    if (q.isEmpty || c.isEmpty) return false;
    return q == c || c.contains(q) || q.contains(c);
  }

  static bool _artistMatches(String query, String candidate) {
    final q = _normalize(query);
    final c = _normalize(candidate);
    if (q.isEmpty || c.isEmpty) return false;
    return q == c || c.contains(q) || q.contains(c);
  }

  /// 去掉版本说明括号，例如「海阔天空 (Live)」→「海阔天空」；
  /// 「遥かなる梦に〜Far away〜 (OT：海阔天空)」不会被误匹配成《海阔天空》。
  static String _titleCore(String value) {
    final stripped = value
        .replaceAll(RegExp(r'[\(\[（【].*?[\)\]）】]'), '')
        .trim();
    return stripped.isEmpty ? value : stripped;
  }

  static String _normalize(String value) {
    var text = value.toLowerCase();
    text = text.replaceAll(RegExp(r'\s+'), '');
    text = text.replaceAll(
      RegExp(r'[()\[\]【】（）<>《》〈〉、,，.。!！?？:：;；~～\-_/\\&+·•]'),
      '',
    );
    text = text
        .replaceAll('"', '')
        .replaceAll("'", '')
        .replaceAll('“', '')
        .replaceAll('”', '')
        .replaceAll('‘', '')
        .replaceAll('’', '');
    return text;
  }
}
