import '../../data/models/song.dart';

/// 是否为网易云渠道歌曲（LX 音源 `wy`）。
bool isNeteaseSong(Song song) {
  final source = (song.lxSource ?? '').trim().toLowerCase();
  if (source == 'wy') return true;
  return source.isEmpty && song.id.startsWith('wy_');
}

/// 从 Song 中取网易云数字歌曲 ID。
String? neteaseSongIdOf(Song song) {
  final meta = song.lxMusicInfo?['meta'];
  if (meta is Map) {
    final id = meta['songId']?.toString().trim() ?? '';
    if (id.isNotEmpty) return id;
  }
  final id = song.id.trim();
  if (id.startsWith('wy_')) {
    final raw = id.substring(3).trim();
    if (raw.isNotEmpty) return raw;
  }
  return null;
}
