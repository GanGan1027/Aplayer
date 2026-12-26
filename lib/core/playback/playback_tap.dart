import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/song.dart';
import '../../providers/player_provider.dart';

/// “点击歌曲时自动播放其下完整歌单”偏好。
///
/// 开启后，搜索结果、榜单、歌单详情等歌曲列表里点击某首歌时会从该歌曲
/// 起播，并把列表中位于它下方的可播放歌曲继续加入队列；关闭时保持原行为
/// （只播放点击的这首歌）。
class PlaybackTapPreferences {
  PlaybackTapPreferences._();

  static const String _autoPlayFullPlaylistKey =
      'auto_play_full_playlist_on_song_tap';

  static final ValueNotifier<bool> autoPlayFullPlaylist = ValueNotifier<bool>(
    false,
  );

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    autoPlayFullPlaylist.value =
        prefs.getBool(_autoPlayFullPlaylistKey) ?? false;
  }

  static Future<void> setAutoPlayFullPlaylist(bool value) async {
    if (autoPlayFullPlaylist.value == value) return;
    autoPlayFullPlaylist.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoPlayFullPlaylistKey, value);
  }
}

/// 歌曲列表点击的统一入口：根据设置决定只播当前歌曲，还是连带其下的歌单。
Future<void> playTappedSong({
  required PlayerProvider player,
  required List<Song> songs,
  required int index,
  bool Function(Song song)? canQueue,
}) async {
  if (index < 0 || index >= songs.length) return;
  final song = songs[index];
  if (!PlaybackTapPreferences.autoPlayFullPlaylist.value) {
    await player.playSong(song);
    return;
  }
  final rest = <Song>[];
  for (var i = index + 1; i < songs.length; i++) {
    final candidate = songs[i];
    if (canQueue != null && !canQueue(candidate)) continue;
    rest.add(candidate);
  }
  await player.playSong(song);
  if (rest.isNotEmpty) {
    await player.insertAfterCurrent(rest);
  }
}
