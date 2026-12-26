import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import 'lx_models.dart';

/// 本机 LX 自定义音源仓库。
///
/// 脚本以 UTF-8 原文保存到应用私有目录，能力表写入 manifest。这样重启后
/// 不需要重新探测脚本，也能在离线时展示每个源支持的平台。
class LxSourceRepository {
  LxSourceRepository._();

  static final LxSourceRepository instance = LxSourceRepository._();

  final List<LxSourceRecord> _sources = [];
  bool _loaded = false;
  Directory? _supportDir;

  List<LxSourceRecord> get sources => List.unmodifiable(_sources);

  Future<Directory> _ensureDir() async {
    if (_supportDir != null) return _supportDir!;
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}${Platform.pathSeparator}lx_sources');
    if (!await dir.exists()) await dir.create(recursive: true);
    _supportDir = dir;
    return dir;
  }

  Future<File> _manifestFile() async {
    final dir = await _ensureDir();
    return File('${dir.path}${Platform.pathSeparator}manifest.json');
  }

  Future<List<LxSourceRecord>> load({bool force = false}) async {
    if (_loaded && !force) return sources;
    final file = await _manifestFile();
    _sources.clear();
    if (await file.exists()) {
      try {
        final raw = jsonDecode(await file.readAsString());
        if (raw is List) {
          for (final item in raw) {
            if (item is Map) {
              final record = LxSourceRecord.fromJson(
                Map<String, dynamic>.from(item),
              );
              final script = await scriptFile(record.id);
              if (record.id.isNotEmpty && await script.exists()) {
                _sources.add(record);
              }
            }
          }
        }
      } catch (_) {
        // manifest 损坏时视为没有已导入音源；脚本文件仍在目录里，
        // 用户可以重新导入，不会影响应用其他功能。
      }
    }
    _sources.sort((a, b) => a.importedAt.compareTo(b.importedAt));
    _loaded = true;
    return sources;
  }

  Future<File> scriptFile(String id) async {
    final dir = await _ensureDir();
    return File('${dir.path}${Platform.pathSeparator}$id.js');
  }

  Future<String> readScript(LxSourceRecord record) async {
    final file = await scriptFile(record.id);
    return file.readAsString();
  }

  Future<void> _save() async {
    final file = await _manifestFile();
    await file.writeAsString(
      jsonEncode([for (final item in _sources) item.toJson()]),
      flush: true,
    );
  }

  /// 导入或更新脚本。调用前应先通过引擎探测获得 [capabilities]。
  Future<LxSourceRecord> addOrUpdate({
    required String script,
    required String fileName,
    required LxSourceMetadata metadata,
    String? sourceUrl,
    required Map<String, LxSourceCapability> capabilities,
  }) async {
    await load();
    final digest = sha1.convert(utf8.encode(script)).toString();
    final id = 'lxsrc_${digest.substring(0, 16)}';
    final file = await scriptFile(id);
    await file.writeAsString(script, flush: true);

    final record = LxSourceRecord(
      id: id,
      fileName: fileName,
      metadata: metadata,
      sourceUrl: sourceUrl,
      importedAt: DateTime.now(),
      enabled: true,
      capabilities: capabilities,
    );
    final index = _sources.indexWhere((item) => item.id == id);
    if (index >= 0) {
      _sources[index] = record;
    } else {
      _sources.add(record);
    }
    await _save();
    return record;
  }

  Future<void> setEnabled(String id, bool enabled) async {
    await load();
    LxSourceRecord? record;
    for (final item in _sources) {
      if (item.id == id) {
        record = item;
        break;
      }
    }
    if (record == null) return;
    record.enabled = enabled;
    await _save();
  }

  Future<void> remove(String id) async {
    await load();
    _sources.removeWhere((item) => item.id == id);
    final file = await scriptFile(id);
    if (await file.exists()) await file.delete();
    await _save();
  }

  Future<List<LxSourceRecord>> enabledForSource(String source) async {
    await load();
    return _sources
        .where((item) => item.enabled && item.supports(source))
        .toList(growable: false);
  }
}
