import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 雾透玻璃底色的全局透明度。
///
/// 独立于 ThemeProvider 的背景设置加载：启动时由 bootstrap 直接播种，
/// 设置页与 FrostedGlass 共用同一个 ValueNotifier，避免异步加载或页面重建
/// 把用户刚调好的值覆盖回默认 1.0。
class FrostedGlassOpacity extends ValueNotifier<double> {
  FrostedGlassOpacity._() : super(1.0);

  static final FrostedGlassOpacity instance = FrostedGlassOpacity._();
  static const String preferenceKey = 'frosted_glass_opacity';

  bool _seeded = false;
  int _writeGeneration = 0;

  double get opacity => value;

  /// 应用启动时从 prefs 播种；若用户已提前操作，保留用户值。
  void seedInitial(double opacity) {
    if (_seeded) return;
    _seeded = true;
    final clamped = opacity.clamp(0.0, 1.0).toDouble();
    if (value != clamped) value = clamped;
  }

  Future<void> setOpacity(double opacity) async {
    final clamped = opacity.clamp(0.0, 1.0).toDouble();
    _seeded = true;
    if (value == clamped) return;
    value = clamped;
    final generation = ++_writeGeneration;
    final prefs = await SharedPreferences.getInstance();
    if (generation != _writeGeneration) return;
    await prefs.setDouble(preferenceKey, clamped);
  }

  @visibleForTesting
  void resetForTesting(double opacity, {bool seeded = true}) {
    _seeded = seeded;
    _writeGeneration++;
    value = opacity.clamp(0.0, 1.0).toDouble();
  }
}
