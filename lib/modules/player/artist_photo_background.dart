import 'package:material_ui/material_ui.dart';

/// 歌手写真背景已随第三方在线接口移除；保留空组件防止旧页面编译失败。
class ArtistPhotoBackground extends StatefulWidget {
  final String hash;
  final ValueChanged<bool>? onHasImages;
  final Object? service;

  const ArtistPhotoBackground({
    super.key,
    required this.hash,
    this.onHasImages,
    this.service,
  });

  @override
  State<ArtistPhotoBackground> createState() => _ArtistPhotoBackgroundState();
}

class _ArtistPhotoBackgroundState extends State<ArtistPhotoBackground> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onHasImages?.call(false);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
