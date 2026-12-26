import '../../data/models/song.dart';
import 'playback_duration_tracker.dart';

class PlayHistorySyncService {
  PlayHistorySyncService._();
  static final PlayHistorySyncService instance = PlayHistorySyncService._();

  void init() {}

  Future<void> onSongStarted({required Song song, required bool playing}) =>
      Future.value();

  Future<void> onSongEnded({required PlaybackEndReason reason}) =>
      Future.value();

  Future<void> onPlayingChanged(bool playing) async {}
  Future<void> onSeek() async {}
  Future<void> discard() async {}
}
