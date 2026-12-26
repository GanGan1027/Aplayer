import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 开发者选项开关。
///
/// 高级界面调节默认隐藏，需要在「设置 → 开发者选项」中点击独立按钮开启。
class DeveloperOptions extends ChangeNotifier {
  DeveloperOptions._();

  static final DeveloperOptions instance = DeveloperOptions._();

  static const String _enabledKey = 'developer_options_enabled';

  bool _enabled = false;
  bool _loaded = false;

  bool get enabled => _enabled;
  bool get loaded => _loaded;

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_enabledKey) ?? false;
    _loaded = true;
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    if (_enabled == value) return;
    _enabled = value;
    _loaded = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
  }
}
