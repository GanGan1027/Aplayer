import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/utils/app_toast.dart';
import '../data/models/song.dart';
import '../data/repositories/favorites_repository.dart';
import '../services/netease/netease_auth.dart';
import '../services/netease/netease_content_service.dart';
import '../services/netease/netease_song_id.dart';

/// 在线歌曲收藏。
///
/// - 未登录网易云时：保存在本机，按歌曲来源独立于本地歌曲收藏；
/// - 已登录且是网易云歌曲：以账号的“我喜欢的音乐”为准，写入/移除同步接口；
/// - 其他平台歌曲：仍保存在本机。
class FavoritesProvider extends ChangeNotifier {
  final FavoritesRepository _repository = FavoritesRepository();
  List<Song> _favorites = [];
  Set<String> _favoriteIds = {};
  List<Song> _cloudFavorites = [];
  Set<String> _cloudFavoriteIds = {};
  // 云端「我喜欢的音乐」按网易云数字 ID 索引，避免 app 内 ID 前缀变化导致红心失配。
  Set<String> _cloudFavoriteNeteaseIds = {};
  String? _lastAuthKey;
  bool _isLoading = false;

  List<Song> get favorites => _favorites;

  /// 当前生效的在线收藏 ID（已登录的网易云歌曲以云端为准）。
  Set<String> get favoriteIds {
    if (NeteaseAuth.instance.isLoggedIn) {
      return {
        ..._favoriteIds.where((id) => !isNeteaseSongId(id)),
        ..._cloudFavoriteIds,
      };
    }
    return {..._favoriteIds};
  }

  bool get isLoading => _isLoading;

  FavoritesProvider({bool autoLoad = true}) {
    if (!autoLoad) return;
    _lastAuthKey = _currentAuthKey();
    NeteaseAuth.instance.addListener(_handleAuthChanged);
    unawaited(loadFavorites());
  }

  /// 测试注入：直接填充云端喜欢集合（不访问网络）。
  @visibleForTesting
  void debugSetCloudFavoritesForTest(List<Song> songs) {
    _cloudFavorites = List<Song>.of(songs);
    _cloudFavoriteIds = songs.map((song) => song.id).toSet();
    _cloudFavoriteNeteaseIds = {
      for (final song in songs)
        if (neteaseSongIdOf(song) case final id?) id,
    };
    notifyListeners();
  }

  String? _currentAuthKey() {
    final auth = NeteaseAuth.instance;
    if (!auth.isLoggedIn) return null;
    return auth.userId ?? '';
  }

  void _handleAuthChanged() {
    final key = _currentAuthKey();
    if (key == _lastAuthKey) return;
    _lastAuthKey = key;
    _cloudFavorites = [];
    _cloudFavoriteIds = {};
    _cloudFavoriteNeteaseIds = {};
    notifyListeners();
    if (key != null) {
      unawaited(_refreshCloudFavorites());
    }
  }

  Future<void> loadFavorites() async {
    _isLoading = true;
    notifyListeners();
    _favorites = await _repository.getFavorites();
    _favoriteIds = _favorites.map((s) => s.id).toSet();
    _isLoading = false;
    notifyListeners();
    await _refreshCloudFavorites();
  }

  Future<void> _refreshCloudFavorites() async {
    if (!NeteaseAuth.instance.isLoggedIn) {
      if (_cloudFavorites.isNotEmpty ||
          _cloudFavoriteIds.isNotEmpty ||
          _cloudFavoriteNeteaseIds.isNotEmpty) {
        _cloudFavorites = [];
        _cloudFavoriteIds = {};
        _cloudFavoriteNeteaseIds = {};
        notifyListeners();
      }
      return;
    }
    final authKey = _currentAuthKey();
    try {
      final songs = await NeteaseContentService.instance.fetchLikedSongs();
      if (authKey != _currentAuthKey()) return;
      _cloudFavorites = songs;
      _cloudFavoriteIds = songs.map((s) => s.id).toSet();
      _cloudFavoriteNeteaseIds = {
        for (final song in songs)
          if (neteaseSongIdOf(song) case final id?) id,
      };
      notifyListeners();
    } catch (error) {
      debugPrint('[Favorites] 读取网易云喜欢列表失败: $error');
    }
  }

  bool isFavorite(String songId) {
    final auth = NeteaseAuth.instance;
    if (auth.isLoggedIn) {
      final neteaseId = neteaseNumericIdFromSongId(songId);
      if (neteaseId != null) {
        return _cloudFavoriteNeteaseIds.contains(neteaseId);
      }
    }
    return _favoriteIds.contains(songId);
  }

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
    final neteaseId = neteaseSongIdOf(song);
    if (neteaseId != null && NeteaseAuth.instance.isLoggedIn) {
      final wasLiked = _cloudFavoriteNeteaseIds.contains(neteaseId);
      try {
        await NeteaseContentService.instance.setSongLiked(
          songId: neteaseId,
          liked: !wasLiked,
        );
      } on NeteaseAuthRequiredException catch (error) {
        showToast(error.message, long: true);
        return;
      } on NeteaseContentException catch (error) {
        debugPrint('[Favorites] 网易云收藏同步失败: $error');
        showToast('网易云收藏失败：${error.message}', long: true);
        return;
      } catch (error) {
        debugPrint('[Favorites] 网易云收藏同步失败: $error');
        showToast('网易云收藏失败，请检查网络后重试', long: true);
        return;
      }
      if (wasLiked) {
        _cloudFavorites.removeWhere(
          (item) => item.id == song.id || neteaseSongIdOf(item) == neteaseId,
        );
        _cloudFavoriteIds.removeWhere(
          (id) => id == song.id || neteaseNumericIdFromSongId(id) == neteaseId,
        );
        _cloudFavoriteNeteaseIds.remove(neteaseId);
      } else {
        _cloudFavorites.add(song);
        _cloudFavoriteIds.add(song.id);
        _cloudFavoriteNeteaseIds.add(neteaseId);
      }
      notifyListeners();
      return;
    }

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

  /// 供系统桥接视图使用的完整收藏列表，含网易云账号里的红心歌曲。
  Future<List<Song>> loadCloudFavoriteSongs() async {
    if (_favorites.isEmpty) await loadFavorites();
    if (NeteaseAuth.instance.isLoggedIn) {
      await _refreshCloudFavorites();
    }
    final seen = <String>{};
    return [
      for (final song in [..._cloudFavorites, ..._favorites])
        if (seen.add(song.id)) song,
    ];
  }

  void invalidateCloudFavoriteSongs() {}

  @override
  void dispose() {
    NeteaseAuth.instance.removeListener(_handleAuthChanged);
    super.dispose();
  }
}
