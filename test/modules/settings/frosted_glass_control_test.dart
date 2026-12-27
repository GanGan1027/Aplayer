import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:md3music/core/a11y/a11y_slider.dart';
import 'package:md3music/core/glass/frosted_glass_opacity.dart';
import 'package:md3music/core/services/desktop_lyric_service.dart';
import 'package:md3music/modules/settings/settings_page.dart';
import 'package:md3music/providers/car_mode_provider.dart';
import 'package:md3music/providers/device_provider.dart';
import 'package:md3music/providers/theme_provider.dart';
import 'package:md3music/providers/tab_config_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _TestPaths extends PathProviderPlatform {
  @override
  Future<String?> getExternalStoragePath() async =>
      Directory('tmp/frosted-glass-settings-test').absolute.path;
}

void main() {
  testWidgets('设置页拖动雾透玻璃滑杆后数值保持', (tester) async {
    FrostedGlassOpacity.instance.resetForTesting(1.0);
    final paths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPaths();
    addTearDown(() => PathProviderPlatform.instance = paths);
    DesktopLyricService.instance.cancelNativeSyncProbeForTesting();

    SharedPreferences.setMockInitialValues({
      'flutter.settings_desktop_mode_enabled': false,
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 1000);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => DeviceProvider()),
          ChangeNotifierProvider(create: (_) => CarModeProvider()),
          ChangeNotifierProvider(create: (_) => TabConfigProvider()),
        ],
        child: const MaterialApp(home: SettingsPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('外观').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('雾透玻璃').first);
    await tester.pumpAndSettle();

    final sliderFinder = find.byType(A11ySlider);
    expect(sliderFinder, findsOneWidget);
    await Provider.of<ThemeProvider>(
      tester.element(sliderFinder),
      listen: false,
    ).backgroundSettingsReady;

    await tester.drag(sliderFinder, const Offset(-220, 0));
    await tester.pumpAndSettle();

    // 拖到中间后不应回弹到 100%。
    final opacity = FrostedGlassOpacity.instance.opacity;
    expect(opacity, lessThan(0.9));
    final percent = '${(opacity * 100).round()}%';
    expect(find.text(percent), findsWidgets);

    // 再等待一帧，确认异步加载已完成不会把数值改回 1.0。
    await tester.pump(const Duration(seconds: 1));
    expect(FrostedGlassOpacity.instance.opacity, closeTo(opacity, 0.001));
  });
}
