import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:md3music/core/services/song_cache_service.dart';
import 'package:md3music/data/models/song.dart';
import 'package:md3music/data/repositories/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

Song _song() => const Song(
  id: 'lx_wy_wy_123',
  title: '黑洞',
  artist: '陈奕迅',
  album: '黑洞',
  duration: Duration(minutes: 4),
  isOnline: true,
  lxSource: 'wy',
  lxMusicInfo: {
    'meta': {'songId': '123'},
  },
);

void main() {
  late Directory tempDir;
  late HttpServer server;
  var requests = 0;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('aplayer_cache_test_');
    requests = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requests++;
      if (request.uri.path == '/bad') {
        request.response.headers.contentType = ContentType.html;
        request.response.write('<html>not audio</html>');
        await request.response.close();
        return;
      }
      request.response.headers.contentType = ContentType('audio', 'mpeg');
      request.response.add([
        0x49,
        0x44,
        0x33,
        0x04,
        ...List<int>.filled(4092, 7),
      ]);
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('缓存后可离线查找、回退音质、统计并清理', () async {
    final service = SongCacheService.test(directory: tempDir);
    final song = _song();
    final url = 'http://127.0.0.1:${server.port}/song.mp3';

    final entry = await service.cacheSong(song: song, quality: '320', url: url);
    expect(entry, isNotNull);
    expect(entry!.bytes, 4096);

    final path = await service.lookup(song.id, '320');
    expect(path, isNotNull);
    expect(await File(path!).length(), 4096);
    // 离线时当前音质没有缓存，回退到该歌曲已缓存的其他音质。
    expect(await service.lookup(song.id, 'flac'), isNotNull);

    final stats = await service.stats();
    expect(stats.count, 1);
    expect(stats.bytes, 4096);

    // 重复缓存不再发起第二次请求。
    await service.cacheSong(song: song, quality: '320', url: url);
    expect(requests, 1);

    await service.clear();
    expect(await service.lookup(song.id, '320'), isNull);
    expect((await service.stats()).count, 0);
  });

  test('播放源开始后按设置自动缓存，默认关闭', () async {
    final service = SongCacheService.test(directory: tempDir);
    final song = _song();
    final url = 'http://127.0.0.1:${server.port}/auto.mp3';

    await service.onPlaybackStarted(song, '320', url);
    expect(await service.lookup(song.id, '320'), isNull);
    expect(requests, 0);

    SharedPreferences.setMockInitialValues({
      SettingsRepository.audioAutoCacheEnabledPreferenceKey: true,
    });
    await service.onPlaybackStarted(song, '320', url);
    expect(await service.lookup(song.id, '320'), isNotNull);
    expect(requests, 1);
  });

  test('HTML 错误页不会写入音频缓存', () async {
    final service = SongCacheService.test(directory: tempDir);
    final song = _song();
    final url = 'http://127.0.0.1:${server.port}/bad';

    final entry = await service.cacheSong(song: song, quality: '320', url: url);
    expect(entry, isNull);
    expect(await service.lookup(song.id, '320'), isNull);
  });
}
