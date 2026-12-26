import 'package:flutter/foundation.dart';

import '../data/models/song.dart';
import '../data/repositories/favorites_repository.dart';

/// 在线歌曲的本地红心收藏（保存在本机，不依赖任何在线音乐账号）。
///
/// 本地歌曲的收藏仍由 [LocalFavoritesProvider] 管理；两者按歌曲来源分开，
/// 避免本地音乐列表的收藏状态被在线歌曲的收藏污染。
class FavoritesProvider extends ChangeNotifier {
  final FavoritesRepository _repository = FavoritesRepository();
  List<Song> _favorites = [];
  Set<String> _favoriteIds = {};
  bool _isLoading = false;

  List<Song> get favorites => _favorites;
  Set<String> get favoriteIds => _favoriteIds;
  bool get isLoading => _isLoading;

  FavoritesProvider() {
    loadFavorites();
  }

  Future<void> loadFavorites() async {
    _isLoading = true;
    notifyListeners();
    _favorites = await _repository.getFavorites();
    _favoriteIds = _favorites.map((s) => s.id).toSet();
    _isLoading = false;
    notifyListeners();
  }

  bool isFavorite(String songId) => _favoriteIds.contains(songId);

  /// 同步收藏 ID 集合（用于“我喜欢”歌单加载后同步状态）。
  void syncFavoriteIds(Set<String> ids) {
    _favoriteIds = {...ids};
    notifyListeners();
  }

  /// 批量添加收藏 ID（用于“我喜欢”歌单加载时同步）。
  void addFavoriteIds(List<String> ids) {
    _favoriteIds.addAll(ids);
    notifyListeners();
  }

  Future<void> toggleFavorite(Song song) async {
    if (_favoriteIds.contains(song.id)) {
      await removeFavorite(song.id);
      return;
    }
    await _repository.addFavorite(song);
    _favorites = await _repository.getFavorites();
    _favoriteIds = _favorites.map((s) => s.id).toSet();
    notifyListeners();
  }

  Future<void> removeFavorite(String songId) async {
    await _repository.removeFavorite(songId);
    _favorites = await _repository.getFavorites();
    _favoriteIds = _favorites.map((s) => s.id).toSet();
    notifyListeners();
  }

  /// 供系统桥接视图使用的完整收藏列表（已按歌曲 id 去重）。
  List<Song> get favoritesForBridge {
    final seen = <String>{};
    return [
      for (final song in _favorites)
        if (seen.add(song.id)) song,
    ];
  }

  /// 兼容旧调用：现在收藏完全来自本机，无需再远程拉取整表。
  Future<List<Song>> loadCloudFavoriteSongs() async {
    if (_favorites.isEmpty) await loadFavorites();
    return favoritesForBridge;
  }

  void invalidateCloudFavoriteSongs() {}
}
