import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:md3music/data/models/song.dart';
import 'package:md3music/services/lx/lx_models.dart';
import 'package:md3music/services/lx/lx_music_mapper.dart';
import 'package:md3music/services/lx/lx_playlist_codec.dart';

Map<String, dynamic> _kwMusicInfo() => {
  'id': 'kw_118990',
  'name': '发如雪',
  'singer': '周杰伦',
  'source': 'kw',
  'interval': '04:59',
  'meta': {
    'songId': '118990',
    'albumName': '十一月的萧邦',
    'albumId': '14466',
    'picUrl': 'https://example.com/cover.jpg',
    'qualitys': [
      {'type': '128k', 'size': '4.0M'},
      {'type': '320k', 'size': '11.4M'},
      {'type': 'flac', 'size': '34.5M'},
    ],
    '_qualitys': {
      '128k': {'size': '4.0M'},
      '320k': {'size': '11.4M'},
      'flac': {'size': '34.5M'},
    },
  },
};

void main() {
  group('LX .lxmc playlist codec', () {
    test('decodes and re-encodes playListPart_v2 v2 schema', () {
      final payload = {
        'type': 'playListPart_v2',
        'data': {
          'id': 'user_list_123',
          'name': '周杰伦精选',
          'source': 'kw',
          'sourceListId': '123',
          'locationUpdateTime': null,
          'list': [_kwMusicInfo()],
        },
      };
      final bytes = gzip.encode(utf8.encode(jsonEncode(payload)));
      expect(bytes.first, 0x1f);
      expect(bytes[1], 0x8b);

      final playlist = LxPlaylistCodec.decode(bytes, fileName: 'test.lxmc');
      expect(playlist.id, 'user_list_123');
      expect(playlist.name, '周杰伦精选');
      expect(playlist.source, 'kw');
      expect(playlist.songCount, 1);
      expect(playlist.musicInfos.single['id'], 'kw_118990');

      final roundtrip = LxPlaylistCodec.encode(playlist);
      expect(roundtrip.first, 0x1f);
      final decoded =
          jsonDecode(utf8.decode(gzip.decode(roundtrip)))
              as Map<String, dynamic>;
      expect(decoded['type'], 'playListPart_v2');
      final data = decoded['data'] as Map<String, dynamic>;
      expect(data['id'], 'user_list_123');
      expect(data['name'], '周杰伦精选');
      expect(data['source'], 'kw');
      expect((data['list'] as List).single['meta']['albumName'], '十一月的萧邦');
      expect((data['list'] as List).single['meta']['songId'], '118990');
    });

    test('accepts legacy v1 playListPart and converts old music fields', () {
      final legacy = {
        'type': 'playListPart',
        'data': {
          'id': 'old_list',
          'name': '旧版歌单',
          'list': [
            {
              'name': '晴天',
              'singer': '周杰伦',
              'source': 'kw',
              'songmid': '440',
              'albumName': '叶惠美',
              'albumId': '10',
              'interval': '04:29',
              'img': 'https://example.com/q.jpg',
              'types': [
                {'type': '128k', 'size': '4.0M'},
                {'type': 'flac', 'size': '30M'},
              ],
              '_types': {
                '128k': {'size': '4.0M'},
                'flac': {'size': '30M'},
              },
            },
          ],
        },
      };
      // LX v1.14.0 曾把 JSON 序列化两次。
      final doubleEncoded = jsonEncode(jsonEncode(legacy));
      final playlist = LxPlaylistCodec.decode(
        gzip.encode(utf8.encode(doubleEncoded)),
      );
      expect(playlist.name, '旧版歌单');
      final info = playlist.musicInfos.single;
      expect(info['id'], 'kw_440');
      expect(info['meta']['songId'], '440');
      expect(info['meta']['albumName'], '叶惠美');
      expect((info['meta']['qualitys'] as List).length, 2);
      expect((info['meta']['_qualitys'] as Map).containsKey('flac'), isTrue);

      final song = LxMusicMapper.toSong(info);
      expect(song.title, '晴天');
      expect(song.artist, '周杰伦');
      expect(song.duration, const Duration(minutes: 4, seconds: 29));
      expect(song.lxSource, 'kw');
      expect(song.isLx, isTrue);
      expect(song.isOnline, isTrue);
    });

    test('accepts plain .json config files', () {
      final payload = {
        'type': 'playListPart_v2',
        'data': {
          'id': 'plain_list',
          'name': 'JSON 歌单',
          'list': [_kwMusicInfo()],
        },
      };
      final playlist = LxPlaylistCodec.decode(
        utf8.encode(jsonEncode(payload)),
        fileName: 'plain.json',
      );
      expect(playlist.id, 'plain_list');
      expect(playlist.songCount, 1);
    });

    test('rejects unrelated JSON', () {
      expect(
        () => LxPlaylistCodec.decode(
          utf8.encode('{"type":"settings","data":{}}'),
        ),
        throwsFormatException,
      );
    });
  });

  group('Song JSON compatibility', () {
    test('keeps lx fields across app persistence roundtrip', () {
      final raw = _kwMusicInfo();
      final song = LxMusicMapper.toSong(raw);
      final restored = Song.fromJson(jsonDecode(jsonEncode(song.toJson())));
      expect(restored.isLx, isTrue);
      expect(restored.lxSource, 'kw');
      expect(restored.lxMusicInfo?['id'], 'kw_118990');
      expect(
        restored.lxMusicInfo?['meta']['_qualitys']['flac']['size'],
        '34.5M',
      );
      expect(restored.id, song.id);
    });

    test('handles tx / kg / wy / mg metadata without losing fields', () {
      final txRaw = {
        'id': 'tx_0027oMO61wWi55',
        'name': '发如雪',
        'singer': '周杰伦',
        'source': 'tx',
        'interval': '04:59',
        'meta': {
          'songId': '0027oMO61wWi55',
          'id': 718475,
          'strMediaMid': '002A6j2q1tdUUP',
          'albumMid': '0024bjiL2aocxT',
          'albumName': '十一月的萧邦',
          'qualitys': [
            {'type': '128k', 'size': '4.6M'},
          ],
          '_qualitys': {
            '128k': {'size': '4.6M'},
          },
        },
      };
      final tx = LxMusicMapper.toSong(txRaw);
      expect(tx.lxMusicInfo?['meta']['strMediaMid'], '002A6j2q1tdUUP');
      expect(tx.lxMusicInfo?['meta']['id'], 718475);
      expect(tx.id, 'lx_tx_tx_0027oMO61wWi55');

      final kgRaw = {
        'id': '20505418_b3a52a7a958bf0aed0ebfba2e9a818b7',
        'name': '晴天',
        'singer': '周杰伦',
        'source': 'kg',
        'interval': '04:29',
        'meta': {
          'songId': '20505418',
          'hash': 'b3a52a7a958bf0aed0ebfba2e9a818b7',
          'albumAudioId': '32100650',
          'albumName': '叶惠美',
          'qualitys': [
            {
              'type': '128k',
              'size': '4.3M',
              'hash': 'b3a52a7a958bf0aed0ebfba2e9a818b7',
            },
          ],
          '_qualitys': {
            '128k': {
              'size': '4.3M',
              'hash': 'b3a52a7a958bf0aed0ebfba2e9a818b7',
            },
          },
        },
      };
      final kg = LxMusicMapper.toSong(kgRaw);
      expect(
        kg.lxMusicInfo?['meta']['hash'],
        'b3a52a7a958bf0aed0ebfba2e9a818b7',
      );
      expect(kg.lxMusicInfo?['meta']['albumAudioId'], '32100650');
    });
  });
}
