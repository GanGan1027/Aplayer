import 'package:flutter_test/flutter_test.dart';
import 'package:md3music/data/models/song.dart';
import 'package:md3music/services/lx/lx_music_mapper.dart';
import 'package:md3music/services/netease/netease_track_matcher.dart';

Song _song({
  required String source,
  required int id,
  required String title,
  required String artist,
  required String interval,
}) {
  return LxMusicMapper.toSong({
    'id':
        '$source'
        '_'
        '$id',
    'name': title,
    'singer': artist,
    'source': source,
    'interval': interval,
    'meta': {
      'songId': '$id',
      'qualitys': <Object>[],
      '_qualitys': <String, Object>{},
    },
  });
}

void main() {
  test('网易云 LX 歌曲直接返回 meta.songId；其他平台不当作精确 ID', () {
    final wy = _song(
      source: 'wy',
      id: 347230,
      title: '海阔天空',
      artist: 'Beyond',
      interval: '05:26',
    );
    final kw = _song(
      source: 'kw',
      id: 40602735,
      title: '海阔天空',
      artist: 'BEYOND',
      interval: '05:24',
    );
    expect(NeteaseTrackMatcher.exactIdForSong(wy), '347230');
    expect(NeteaseTrackMatcher.exactIdForSong(kw), isNull);
  });

  test('按时长跳过 4 分钟版本，选择 5:26 的网易云版本', () {
    final songs = [
      _song(
        source: 'wy',
        id: 1357375695,
        title: '海阔天空',
        artist: 'Beyond',
        interval: '03:59',
      ),
      _song(
        source: 'wy',
        id: 347230,
        title: '海阔天空',
        artist: 'Beyond',
        interval: '05:26',
      ),
      _song(
        source: 'wy',
        id: 347351,
        title: '海阔天空',
        artist: 'Beyond',
        interval: '05:25',
      ),
    ];

    final match = NeteaseTrackMatcher.pickBest(
      songs,
      title: '海阔天空',
      artist: 'BEYOND',
      durationMs: 324000,
    );

    expect(match?.id, '347230');
  });

  test('拒绝歌手不匹配的候选，版本括号不影响同名匹配', () {
    final songs = [
      _song(
        source: 'wy',
        id: 1,
        title: '海阔天空',
        artist: '张学友',
        interval: '05:24',
      ),
      _song(
        source: 'wy',
        id: 2,
        title: '海阔天空 (Live)',
        artist: 'Beyond',
        interval: '05:25',
      ),
    ];

    final wrongArtist = NeteaseTrackMatcher.pickBest(
      songs.take(1),
      title: '海阔天空',
      artist: 'BEYOND',
      durationMs: 324000,
    );
    final live = NeteaseTrackMatcher.pickBest(
      songs,
      title: '海阔天空',
      artist: 'BEYOND',
      durationMs: 324000,
    );

    expect(wrongArtist, isNull);
    expect(live?.id, '2');
  });
}
