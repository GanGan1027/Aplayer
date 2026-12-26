import 'package:material_ui/material_ui.dart';

import '../data/models/song.dart';
import '../modules/lx/lx_widgets.dart';

/// 歌曲菜单的「添加到歌单」入口：
/// - 网易云歌曲走网易云在线歌单；
/// - 其他 LX 自定义音源歌曲写入本机 LX 歌单；
/// - 本地文件与没有在线音源信息的歌曲不提供写入。
Future<void> showAddToPlaylistDialog(BuildContext context, Song song) async {
  if (!song.isOnline) return;
  await showLxAddToPlaylistSheet(context, song);
}
