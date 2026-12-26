import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/settings_repository.dart';
import '../../providers/player_provider.dart';
import '../../services/netease/netease_auth.dart';
import '../../services/netease/netease_content_service.dart';

/// 启动自动播放的结果。
typedef StartupAutoPlayResult = ({bool started, bool openPlayerPage});

/// 启动时自动播放的音源。
///
/// `value` 是持久化的稳定字符串，`label` 仅用于设置页展示。
enum StartupAutoPlaySource {
  resume('resume', '继续上次播放'),
  daily('daily', '网易云每日推荐'),
  fmHeart('fmHeart', '网易云私人 FM'),
  fmExplore('fmExplore', '网易云私人 FM · 探索'),
  fmNiche('fmNiche', '网易云私人 FM · 轻音乐'),
  fmRadio('fmRadio', '网易云私人 FM · 电台'),
  homeDiscover('homeDiscover', '网易云新歌推荐');

  const StartupAutoPlaySource(this.value, this.label);

  final String value;
  final String label;

  static StartupAutoPlaySource fromValue(String? value) {
    for (final source in StartupAutoPlaySource.values) {
      if (source.value == value) return source;
    }
    return StartupAutoPlaySource.resume;
  }

  bool get needsLogin =>
      this != StartupAutoPlaySource.resume &&
      this != StartupAutoPlaySource.daily &&
      this != StartupAutoPlaySource.homeDiscover;
}

/// 冷启动自动播放的编排器：只使用网易云公开/登录接口与当前 LX 音源。
class StartupAutoPlay {
  StartupAutoPlay._();

  static bool _started = false;

  static Future<StartupAutoPlayResult> maybeAutoPlay({
    required PlayerProvider player,
  }) async {
    if (_started) return const (started: false, openPlayerPage: false);
    _started = true;

    final settings = SettingsRepository();
    if (!await settings.getStartupAutoPlayEnabled()) {
      return const (started: false, openPlayerPage: false);
    }
    final openPlayerPage = await settings.getStartupAutoPlayOpenPage();
    const skipped = (started: false, openPlayerPage: false);

    try {
      await player.audioReady;
      if (player.isPlaying) return skipped;

      final source = StartupAutoPlaySource.fromValue(
        await settings.getStartupAutoPlaySource(),
      );
      if (source == StartupAutoPlaySource.resume &&
          player.currentSong == null) {
        return skipped;
      }

      if (source.needsLogin && !NeteaseAuth.instance.isLoggedIn) {
        return skipped;
      }

      if (!await _play(source, player)) return skipped;
      return (started: true, openPlayerPage: openPlayerPage);
    } catch (e) {
      debugPrint('[StartupAutoPlay] 起播失败: $e');
      return skipped;
    }
  }

  static Future<bool> _play(
    StartupAutoPlaySource source,
    PlayerProvider player,
  ) async {
    switch (source) {
      case StartupAutoPlaySource.resume:
        await player.resume();
      case StartupAutoPlaySource.daily:
        final songs = await NeteaseContentService.instance.fetchDailySongs();
        if (songs.isEmpty) return false;
        await player.playOnlinePlaylist(songs, 0);
      case StartupAutoPlaySource.fmHeart:
      case StartupAutoPlaySource.fmExplore:
      case StartupAutoPlaySource.fmNiche:
      case StartupAutoPlaySource.fmRadio:
        final songs = await NeteaseContentService.instance.fetchFmSongs();
        if (songs.isEmpty) return false;
        await player.playOnlinePlaylist(songs, 0);
      case StartupAutoPlaySource.homeDiscover:
        final songs = await NeteaseContentService.instance.fetchNewSongs();
        if (songs.isEmpty) return false;
        await player.playOnlinePlaylist(songs, 0);
    }
    return player.currentSong != null;
  }

  @visibleForTesting
  static void debugReset() => _started = false;
}
