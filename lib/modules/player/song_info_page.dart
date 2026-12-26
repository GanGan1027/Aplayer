import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/player_provider.dart';

/// 旧版「歌曲信息」页保留为通用播放信息页：显示当前曲目、队列与音频格式，
/// 不再包含任何第三方在线匹配或音效能力。
class SongInfoPage extends StatelessWidget {
  const SongInfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final song = player.currentSong;
    return Scaffold(
      appBar: AppBar(title: const Text('歌曲信息')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (song == null) const ListTile(title: Text('当前没有播放歌曲')),
          if (song != null) ...[
            ListTile(title: Text(song.displayName)),
            ListTile(title: Text(song.artist)),
            ListTile(title: Text(song.album)),
            ListTile(title: Text('音质：${player.currentQualityLabel}')),
          ],
        ],
      ),
    );
  }
}
