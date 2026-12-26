import 'package:material_ui/material_ui.dart';

/// 播放页歌词内容底部的柔和渐隐。
///
/// 与歌词自身的整页渐隐叠用：在歌词与底部页签/控制区之间再加一层淡出，
/// 让内容边缘融入背景，而不是在 12dp 留白处戛然而止。
/// 仅包歌词内容本身，右下角伴唱/翻译按钮在遮罩之外保持清晰可见。
class PlayerContentBottomFade extends StatelessWidget {
  const PlayerContentBottomFade({
    super.key,
    required this.child,
    this.fadeHeight = 28.0,
  });

  final Widget child;
  final double fadeHeight;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (Rect bounds) {
        final height = bounds.height;
        final fadeStop = height <= 0
            ? 0.0
            : (1.0 - fadeHeight / height).clamp(0.0, 1.0).toDouble();
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const <Color>[
            Color(0xFFFFFFFF),
            Color(0xFFFFFFFF),
            Color(0x00FFFFFF),
          ],
          stops: <double>[0.0, fadeStop, 1.0],
        ).createShader(bounds);
      },
      blendMode: BlendMode.dstIn,
      child: child,
    );
  }
}
