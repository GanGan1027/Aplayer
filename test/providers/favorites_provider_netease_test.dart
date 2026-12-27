import 'package:flutter_test/flutter_test.dart';
import 'package:md3music/data/models/song.dart';
import 'package:md3music/providers/favorites_provider.dart';
import 'package:md3music/services/netease/netease_auth.dart';
import 'package:md3music/services/netease/netease_song_id.dart';
import 'package:shared_preferences/shared_preferences.dart';

Song _song({required String id, String source = 'wy', String? metaSongId}) {
  return Song(
    id: id,
    title: '黑洞',
    artist: '陈奕迅',
    album: '黑洞',
    duration: const Duration(minutes: 4),
    lxSource: source,
    lxMusicInfo: {
      'meta': {if (metaSongId != null) 'songId': metaSongId},
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await NeteaseAuth.instance.logout();
  });

  tearDown(() async {
    await NeteaseAuth.instance.logout();
  });

  test('网易云 ID 解析兼容 lx_wy_wy_ 和 wy_ 前缀', () {
    expect(isNeteaseSongId('lx_wy_wy_123'), isTrue);
    expect(isNeteaseSongId('wy_123'), isTrue);
    expect(neteaseNumericIdFromSongId('lx_wy_wy_123'), '123');
    expect(neteaseNumericIdFromSongId('wy_123'), '123');
    expect(neteaseNumericIdFromSongId('lx_kw_123'), isNull);
    expect(neteaseSongIdOf(_song(id: 'lx_wy_wy_123')), '123');
  });

  test('非网易云来源的 meta.songId 不会被当作网易云歌曲 ID', () {
    final kwSong = _song(id: 'lx_kw_123', source: 'kw', metaSongId: '123');
    expect(neteaseSongIdOf(kwSong), isNull);
    expect(isNeteaseSong(kwSong), isFalse);
  });

  test('已登录时红心状态按网易云数字 ID 匹配云端喜欢', () async {
    await NeteaseAuth.instance.saveCookie(
      'MUSIC_U=test-cookie; __csrf=test-csrf',
      userId: '10086',
    );
    final provider = FavoritesProvider(autoLoad: false);
    addTearDown(provider.dispose);
    provider.debugSetCloudFavoritesForTest([
      _song(id: 'lx_wy_wy_123', metaSongId: '123'),
    ]);

    expect(provider.isFavorite('lx_wy_wy_123'), isTrue);
    expect(provider.isFavorite('wy_123'), isTrue);
    expect(provider.isFavorite('lx_wy_wy_456'), isFalse);
  });
}
