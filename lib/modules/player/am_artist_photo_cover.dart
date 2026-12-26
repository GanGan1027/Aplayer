import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// 歌手写真已随第三方在线接口移除。保留空数据源，避免设置项与播放页崩溃。
class ArtistPhotoService {
  ArtistPhotoService._();
  static final ArtistPhotoService instance = ArtistPhotoService._();

  Future<List<String>> load({
    required String hash,
    int count = 20,
    String? artistId,
    String? artistName,
  }) async => const <String>[];

  static List<String> parseUrls(
    String body, {
    String? artistId,
    String? artistName,
  }) => const <String>[];
}

/// 兼容旧 AM 播放页的写真控制器，但不再产生任何图片。
class ArtistPhotoController extends ChangeNotifier {
  String get hash => '';
  bool get hasImages => false;
  static final ValueNotifier<String?> _emptyUrl = ValueNotifier<String?>(null);
  ValueListenable<String?> get currentUrl => _emptyUrl;

  Future<void> setHash(String newHash, {required int intervalSeconds}) async {}
  void seedFromCache(String hash) {}
  void setInterval(int intervalSeconds) {}
  void dispose() {}
}

enum AmPhotoFeather { vertical, horizontal, rightEdge, none }

class AmArtistPhotoCover extends StatelessWidget {
  final ValueListenable<String?> currentUrl;
  final AmPhotoFeather feather;
  final double photoWidthFraction;
  final double opacity;

  const AmArtistPhotoCover({
    super.key,
    required this.currentUrl,
    this.feather = AmPhotoFeather.vertical,
    this.photoWidthFraction = 1.0,
    this.opacity = 1.0,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
