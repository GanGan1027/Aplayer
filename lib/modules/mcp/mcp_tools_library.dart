import 'package:md3music/modules/mcp/mcp_ports.dart';
import 'package:md3music/modules/mcp/mcp_tool.dart';
import 'package:md3music/modules/mcp/mcp_tools_app.dart';
import 'package:md3music/modules/mcp/mcp_tools_player.dart';

/// 本地曲库工具（依赖 [McpLocalLibrarySource] + [McpPlayerControl]）。
List<McpTool> buildLocalTools({
  required McpLocalLibrarySource local,
  required McpPlayerControl control,
}) => <McpTool>[
  McpTool(
    name: 'md3_search_local_songs',
    description: '在手机本地曲库中搜索歌曲（按歌名/歌手），返回 id/title/artist/album/duration_ms。',
    inputSchema: <String, Object?>{
      'type': 'object',
      'properties': <String, Object?>{
        'keyword': <String, Object?>{'type': 'string', 'description': '搜索关键词'},
        'limit': <String, Object?>{
          'type': 'integer',
          'description': '返回条数 1-30，默认 10',
        },
      },
      'required': <Object?>['keyword'],
    },
    group: kMcpGroupDiscovery,
    handler: (args) async {
      final keyword = requireString(args, 'keyword');
      final limit = optionalInt(args, 'limit', fallback: 10, min: 1, max: 30);
      final songs = local.search(keyword, limit: limit);
      return McpToolResult(<String, Object?>{
        'keyword': keyword,
        'count': songs.length,
        'items': songs
            .map(
              (s) => <String, Object?>{
                'id': s.id,
                'title': s.title,
                'artist': s.artist,
                'album': s.album,
                'duration_ms': s.duration.inMilliseconds,
                'is_online': s.isOnline,
              },
            )
            .toList(growable: false),
      });
    },
  ),
  McpTool(
    name: 'md3_play_local_song',
    description: '播放本地曲库中指定 id 的歌曲（id 来自 md3_search_local_songs）。',
    inputSchema: <String, Object?>{
      'type': 'object',
      'properties': <String, Object?>{
        'id': <String, Object?>{'type': 'string', 'description': '本地歌曲 id'},
      },
      'required': <Object?>['id'],
    },
    isMutating: true,
    group: kMcpGroupDiscovery,
    handler: (args) async {
      final id = requireString(args, 'id');
      final song = local.findById(id);
      if (song == null) return McpToolResult.error('本地曲库中没有 id 为 $id 的歌曲');
      await control.playSong(song);
      return McpToolResult(<String, Object?>{
        'playing': true,
        'title': song.title,
        'artist': song.artist,
      });
    },
  ),
];

/// 全部工具的装配入口：播放器工具 + 本机曲库 + App 功能工具。
List<McpTool> buildMcpTools({
  required McpPlayerControl control,
  McpLocalLibrarySource? localLibrary,
  McpAppFeaturesPort? appFeatures,
}) => <McpTool>[
  ...buildPlayerTools(control),
  if (localLibrary != null)
    ...buildLocalTools(local: localLibrary, control: control),
  if (appFeatures != null) ...buildAppFeaturesTools(appFeatures),
];
