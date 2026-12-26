import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:md3music/data/repositories/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'liquid glass defaults on for Android when preference is absent',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      SharedPreferences.setMockInitialValues(<String, Object>{});

      expect(await SettingsRepository().getLiquidGlassEnabled(), isTrue);
    },
  );

  test('an explicit opt-out is respected on Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues(<String, Object>{
      'flutter.settings_liquid_glass_enabled': false,
    });

    expect(await SettingsRepository().getLiquidGlassEnabled(), isFalse);
  });

  test('liquid glass stays off by default on Windows', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    SharedPreferences.setMockInitialValues(<String, Object>{});

    expect(await SettingsRepository().getLiquidGlassEnabled(), isFalse);
  });
}
