import '../../data/models/song.dart';

/// 是否为网易云渠道歌曲（LX 音源 `wy`）。
bool isNeteaseSong(Song song) {
  final source = (song.lxSource ?? '').trim().toLowerCase();
  if (source == 'wy') return true;
  return source.isEmpty && isNeteaseSongId(song.id);
}

/// 是否为网易云歌曲的 app 内 ID（兼容 `wy_123`、`lx_wy_123`、`lx_wy_wy_123`）。
bool isNeteaseSongId(String songId) {
  final id = songId.trim();
  return id.startsWith('wy_') || id.startsWith('lx_wy_');
}

/// 从 app 内 ID 取出网易云数字歌曲 ID。
///
/// LX 映射层会再包一层 `lx_wy_`，因此实际常见形态是 `lx_wy_wy_<id>`；
/// 网易云内容服务也可能直接给 `wy_<id>`。
String? neteaseNumericIdFromSongId(String songId) {
  var id = songId.trim();
  if (!isNeteaseSongId(id)) return null;
  if (id.startsWith('lx_wy_')) {
    id = id.substring('lx_wy_'.length);
  }
  while (id.startsWith('wy_')) {
    id = id.substring(3);
  }
  return id.isEmpty ? null : id;
}

/// 从 Song 中取网易云数字歌曲 ID。
String? neteaseSongIdOf(Song song) {
  // 只有网易云渠道的 meta.songId 才是网易云歌曲 ID；其他 LX 来源的 meta.songId
  // 是各自平台的 ID，不能拿去调用网易云收藏/评论/歌单接口。
  if (!isNeteaseSong(song)) return null;
  final meta = song.lxMusicInfo?['meta'];
  if (meta is Map) {
    final id = meta['songId']?.toString().trim() ?? '';
    if (id.isNotEmpty) return id;
  }
  return neteaseNumericIdFromSongId(song.id);
}
