import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'lx_models.dart';

/// 本机 LX 歌单仓库（`.lxmc` 解出来的 `playListPart_v2` 数据）。
class LxPlaylistStore {
  LxPlaylistStore._();

  static final LxPlaylistStore instance = LxPlaylistStore._();

  final List<LxPlaylist> _playlists = [];
  bool _loaded = false;
  Directory? _supportDir;

  List<LxPlaylist> get playlists => List.unmodifiable(_playlists);

  Future<Directory> _ensureDir() async {
    if (_supportDir != null) return _supportDir!;
    final support = await getApplicationSupportDirectory();
    final dir = Directory(
      '${support.path}${Platform.pathSeparator}lx_playlists',
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    _supportDir = dir;
    return dir;
  }

  Future<File> _file() async {
    final dir = await _ensureDir();
    return File('${dir.path}${Platform.pathSeparator}playlists.json');
  }

  Future<List<LxPlaylist>> load({bool force = false}) async {
    if (_loaded && !force) return playlists;
    final file = await _file();
    _playlists.clear();
    if (await file.exists()) {
      try {
        final raw = jsonDecode(await file.readAsString());
        if (raw is List) {
          for (final item in raw) {
            if (item is Map) {
              final playlist = LxPlaylist.fromStorageJson(
                Map<String, dynamic>.from(item),
              );
              if (playlist.id.isNotEmpty) _playlists.add(playlist);
            }
          }
        }
      } catch (_) {
        // 数据损坏时不阻塞启动，空列表比崩溃更可恢复。
      }
    }
    _playlists.sort((a, b) => b.importedAt.compareTo(a.importedAt));
    _loaded = true;
    return playlists;
  }

  Future<void> _save() async {
    final file = await _file();
    await file.writeAsString(
      jsonEncode([for (final item in _playlists) item.toStorageJson()]),
      flush: true,
    );
  }

  Future<LxPlaylist> importPlaylist(LxPlaylist incoming) async {
    await load();
    var id = incoming.id;
    if (_playlists.any((item) => item.id == id)) {
      id = '${incoming.id}__${DateTime.now().microsecondsSinceEpoch}';
    }
    final playlist = LxPlaylist(
      id: id,
      name: incoming.name,
      source: incoming.source,
      sourceListId: incoming.sourceListId,
      locationUpdateTime: incoming.locationUpdateTime,
      musicInfos: [
        for (final item in incoming.musicInfos) Map<String, dynamic>.from(item),
      ],
      importedAt: DateTime.now(),
    );
    _playlists.insert(0, playlist);
    await _save();
    return playlist;
  }

  Future<LxPlaylist> createPlaylist(String name) async {
    await load();
    final clean = name.trim();
    final playlist = LxPlaylist(
      id: 'lx_${DateTime.now().microsecondsSinceEpoch}',
      name: clean.isEmpty ? '新建歌单' : clean,
      musicInfos: [],
    );
    _playlists.insert(0, playlist);
    await _save();
    return playlist;
  }

  Future<void> deletePlaylist(String id) async {
    await load();
    _playlists.removeWhere((item) => item.id == id);
    await _save();
  }

  Future<bool> addSong(String playlistId, Map<String, dynamic> raw) async {
    await load();
    LxPlaylist? playlist;
    for (final item in _playlists) {
      if (item.id == playlistId) {
        playlist = item;
        break;
      }
    }
    if (playlist == null) return false;
    final incomingId = (raw['id'] ?? '').toString();
    final exists = playlist.musicInfos.any(
      (item) => (item['id'] ?? '').toString() == incomingId,
    );
    if (exists) return false;
    playlist.musicInfos.add(Map<String, dynamic>.from(raw));
    await _save();
    return true;
  }

  Future<void> removeSong(String playlistId, String rawId) async {
    await load();
    LxPlaylist? playlist;
    for (final item in _playlists) {
      if (item.id == playlistId) {
        playlist = item;
        break;
      }
    }
    if (playlist == null) return;
    playlist.musicInfos.removeWhere(
      (item) => (item['id'] ?? '').toString() == rawId,
    );
    await _save();
  }

  LxPlaylist? findById(String id) {
    for (final playlist in _playlists) {
      if (playlist.id == id) return playlist;
    }
    return null;
  }
}
