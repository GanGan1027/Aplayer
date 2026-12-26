/// 兼容层的数据模型。
///
/// 这里刻意不依赖 Flutter，方便单元测试、命令行工具与后台服务复用。
library;

const List<String> kLxOnlineSources = ['kw', 'tx', 'wy', 'mg'];

const Map<String, String> kLxSourceLabels = {
  'kw': '酷我音乐',
  'tx': 'QQ 音乐',
  'wy': '网易云音乐',
  'mg': '咪咕音乐',
  'local': '本地音乐',
};

const List<String> kLxQualitys = ['128k', '320k', 'flac', 'flac24bit'];

const Map<String, String> kLxQualityLabels = {
  '128k': '标准',
  '320k': '高品',
  'flac': '无损',
  'flac24bit': 'Hi-Res',
};

String lxSourceLabel(String? source) =>
    kLxSourceLabels[source ?? ''] ?? (source ?? '未知平台');

String lxQualityLabel(String? quality) =>
    kLxQualityLabels[quality ?? ''] ?? (quality ?? '');

/// 将 App 内的音质代码映射为 LX 自定义源使用的音质代码。
String lxQualityFromApp(String quality) {
  switch (quality) {
    case '128':
    case '128k':
      return '128k';
    case '320':
    case '320k':
      return '320k';
    case 'flac':
      return 'flac';
    case 'high':
    case 'flac24bit':
      return 'flac24bit';
    default:
      return '128k';
  }
}

/// 将 LX 音质代码映射为 App 内 [AudioQuality.value] 能识别的代码。
String lxQualityToApp(String quality) {
  switch (quality) {
    case '320k':
      return '320';
    case 'flac':
      return 'flac';
    case 'flac24bit':
      return 'high';
    case '128k':
    default:
      return '128';
  }
}

/// 请求某个音质时允许降级的顺序。
List<String> lxQualityFallbackOrder(String requestedQuality) {
  switch (lxQualityFromApp(requestedQuality)) {
    case 'flac24bit':
      return const ['flac24bit', 'flac', '320k', '128k'];
    case 'flac':
      return const ['flac', '320k', '128k'];
    case '320k':
      return const ['320k', '128k'];
    case '128k':
    default:
      return const ['128k'];
  }
}

/// 从脚本头部注释解析出的信息。
class LxSourceMetadata {
  final String name;
  final String description;
  final String version;
  final String author;
  final String homepage;

  const LxSourceMetadata({
    required this.name,
    this.description = '',
    this.version = '',
    this.author = '',
    this.homepage = '',
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'description': description,
    'version': version,
    'author': author,
    'homepage': homepage,
  };

  /// 与兼容格式相同的 `@tag` 注释约定。找不到时用文件名兜底。
  factory LxSourceMetadata.parse(String script, {String? fallbackName}) {
    String pick(String tag) {
      final match = RegExp(
        '@$tag\\s+([^\\r\\n*]+)',
        caseSensitive: false,
      ).firstMatch(script);
      return (match?.group(1) ?? '').trim();
    }

    var name = pick('name');
    if (name.isEmpty) {
      var base = (fallbackName ?? '').split(RegExp(r'[/\\]')).last.trim();
      base = base.replaceFirst(
        RegExp(r'\.(js|txt)$', caseSensitive: false),
        '',
      );
      name = base.isEmpty ? '未命名音源' : base;
    }
    var author = pick('author');
    return LxSourceMetadata(
      name: name,
      description: pick('description'),
      version: pick('version'),
      author: author,
      homepage: pick('homepage'),
    );
  }
}

class LxSourceCapability {
  final String name;
  final String type;
  final List<String> actions;
  final List<String> qualitys;

  const LxSourceCapability({
    required this.name,
    this.type = 'music',
    required this.actions,
    required this.qualitys,
  });

  bool get providesMusicUrl => actions.contains('musicUrl');

  factory LxSourceCapability.fromJson(Map<String, dynamic> json) {
    return LxSourceCapability(
      name: (json['name'] ?? '').toString(),
      type: (json['type'] ?? 'music').toString(),
      actions: [
        for (final item in (json['actions'] as List? ?? const []))
          item.toString(),
      ],
      qualitys: [
        for (final item in (json['qualitys'] as List? ?? const []))
          if (kLxQualitys.contains(item.toString())) item.toString(),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'type': type,
    'actions': actions,
    'qualitys': qualitys,
  };
}

/// `send(inited, {sources: {...}})` 的能力表。
class LxSourceInitInfo {
  final Map<String, LxSourceCapability> sources;

  const LxSourceInitInfo(this.sources);

  bool get isEmpty => sources.isEmpty;

  factory LxSourceInitInfo.fromInitData(Map<String, dynamic> data) {
    final rawSources = data['sources'];
    final result = <String, LxSourceCapability>{};
    if (rawSources is Map) {
      rawSources.forEach((key, value) {
        if (value is! Map) return;
        final map = Map<String, dynamic>.from(value);
        if ((map['type'] ?? 'music').toString() != 'music') return;
        result[key.toString()] = LxSourceCapability.fromJson(map);
      });
    }
    return LxSourceInitInfo(result);
  }

  Map<String, dynamic> toJson() => {
    for (final entry in sources.entries) entry.key: entry.value.toJson(),
  };
}

class LxSourceRecord {
  final String id;
  final String fileName;
  final LxSourceMetadata metadata;
  final String? sourceUrl;
  final DateTime importedAt;
  bool enabled;
  final Map<String, LxSourceCapability> capabilities;

  LxSourceRecord({
    required this.id,
    required this.fileName,
    required this.metadata,
    this.sourceUrl,
    required this.importedAt,
    this.enabled = true,
    this.capabilities = const {},
  });

  factory LxSourceRecord.fromJson(Map<String, dynamic> json) {
    final capabilities = <String, LxSourceCapability>{};
    final raw = json['capabilities'] is Map
        ? json['capabilities'] as Map
        : const {};
    raw.forEach((key, value) {
      if (value is Map) {
        capabilities[key.toString()] = LxSourceCapability.fromJson(
          Map<String, dynamic>.from(value),
        );
      }
    });
    return LxSourceRecord(
      id: (json['id'] ?? '').toString(),
      fileName: (json['fileName'] ?? '').toString(),
      metadata: LxSourceMetadata.parse(
        (json['metadata'] as Map? ?? const {}).entries
            .map((e) => '@${e.key} ${e.value}\n')
            .join(),
        fallbackName: (json['fileName'] ?? '').toString(),
      ),
      sourceUrl: json['sourceUrl'] as String?,
      importedAt:
          DateTime.tryParse((json['importedAt'] ?? '').toString()) ??
          DateTime.now(),
      enabled: (json['enabled'] as bool?) ?? true,
      capabilities: capabilities,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'fileName': fileName,
    'metadata': metadata.toJson(),
    'sourceUrl': sourceUrl,
    'importedAt': importedAt.toIso8601String(),
    'enabled': enabled,
    'capabilities': {
      for (final entry in capabilities.entries) entry.key: entry.value.toJson(),
    },
  };

  bool supports(String source, {String action = 'musicUrl'}) {
    final cap = capabilities[source];
    if (cap == null || cap.type != 'music') return false;
    return cap.actions.contains(action);
  }

  Set<String> get supportedSources => {
    for (final entry in capabilities.entries)
      if (entry.value.type == 'music' && entry.value.providesMusicUrl)
        entry.key,
  };

  List<String> qualitiesFor(String source) =>
      capabilities[source]?.qualitys ?? const [];
}

/// 一条 LX 源解析结果。
class LxResolvedUrl {
  final String url;
  final String lxQuality;
  final String appQuality;

  const LxResolvedUrl({
    required this.url,
    required this.lxQuality,
    required this.appQuality,
  });
}

class LxSourceException implements Exception {
  final String message;

  const LxSourceException(this.message);

  @override
  String toString() => message;
}

/// 与 `playListPart_v2` 数据对齐的歌单。
///
/// [musicInfos] 里保存的是原样的 MusicInfo Map，因此导入 -> 导出可以
/// 无损往返，包括各平台特有的 meta 字段。
class LxPlaylist {
  String id;
  String name;
  String? source;
  String? sourceListId;
  int? locationUpdateTime;
  final List<Map<String, dynamic>> musicInfos;
  final DateTime importedAt;

  LxPlaylist({
    required this.id,
    required this.name,
    this.source,
    this.sourceListId,
    this.locationUpdateTime,
    required this.musicInfos,
    DateTime? importedAt,
  }) : importedAt = importedAt ?? DateTime.now();

  int get songCount => musicInfos.length;

  factory LxPlaylist.fromStorageJson(Map<String, dynamic> json) {
    return LxPlaylist(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '未命名歌单').toString(),
      source: json['source'] as String?,
      sourceListId: json['sourceListId'] as String?,
      locationUpdateTime: (json['locationUpdateTime'] as num?)?.toInt(),
      musicInfos: [
        for (final raw in (json['musicInfos'] as List? ?? const []))
          if (raw is Map) Map<String, dynamic>.from(raw),
      ],
      importedAt:
          DateTime.tryParse((json['importedAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toStorageJson() => {
    'id': id,
    'name': name,
    'source': source,
    'sourceListId': sourceListId,
    'locationUpdateTime': locationUpdateTime,
    'musicInfos': musicInfos,
    'importedAt': importedAt.toIso8601String(),
  };

  /// 导出为 `playListPart_v2` 的 `data` 载荷。
  Map<String, dynamic> toLxDataJson() => {
    'id': id,
    'name': name,
    'source': source,
    'sourceListId': sourceListId,
    'locationUpdateTime': locationUpdateTime,
    'list': musicInfos,
  };
}
