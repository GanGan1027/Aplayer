import 'package:flutter/foundation.dart';

import 'playback_duration_tracker.dart';

/// 云端听歌上报兼容层。云端上报已移除，这里只保留播放器所需的只读状态。
class ListenReportService {
  ListenReportService._();
  static final ListenReportService instance = ListenReportService._();

  final PlaybackDurationTracker tracker = PlaybackDurationTracker();

  void setDeviceInfoLoader(Future<void> Function() loader) {}
  void setDeviceInfo({String? deviceModel, String? systemVersion}) {}

  Future<void> onSongStarted({
    required String songId,
    required String mixsongid,
    required bool playing,
  }) async {}
  Future<void> onSongEnded({required PlaybackEndReason reason}) =>
      Future.value();
  Future<void> onPlayingChanged(bool playing) async {}
  Future<void> onSeek() async {}
  Future<void> discard() async {}
}
