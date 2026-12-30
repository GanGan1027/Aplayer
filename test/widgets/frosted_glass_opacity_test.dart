import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:md3music/core/glass/frosted_glass_opacity.dart';
import 'package:md3music/widgets/frosted_glass.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FrostedGlassOpacity.instance.resetForTesting(1.0);
  });

  testWidgets('FrostedGlass 会按独立透明度缩放玻璃底色', (tester) async {
    FrostedGlassOpacity.instance.resetForTesting(0.5);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FrostedGlass(
            tintColor: Colors.white,
            tintAlpha: 0.6,
            child: SizedBox(width: 40, height: 40),
          ),
        ),
      ),
    );

    Color tintColor() => tester
        .widget<ColoredBox>(
          find.descendant(
            of: find.byType(FrostedGlass),
            matching: find.byType(ColoredBox),
          ),
        )
        .color;

    expect(tintColor().a, closeTo(0.3, 0.001));

    await FrostedGlassOpacity.instance.setOpacity(0.25);
    await tester.pump();

    expect(tintColor().a, closeTo(0.15, 0.001));
  });

  testWidgets('透明度为 0 时移除固定模糊层', (tester) async {
    FrostedGlassOpacity.instance.resetForTesting(0.0);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FrostedGlass(
            blurRadius: 24,
            child: SizedBox(width: 40, height: 40),
          ),
        ),
      ),
    );

    expect(
      find.descendant(
        of: find.byType(FrostedGlass),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
    );
  });

  testWidgets('启动播种不会覆盖用户已调整的透明度', (tester) async {
    final opacity = FrostedGlassOpacity.instance;
    opacity.resetForTesting(1.0, seeded: false);

    await opacity.setOpacity(0.4);
    opacity.seedInitial(1.0);

    expect(opacity.opacity, closeTo(0.4, 0.001));
  });

  testWidgets('透明度写入后能持久化并在重启播种时恢复', (tester) async {
    final opacity = FrostedGlassOpacity.instance;
    opacity.resetForTesting(1.0, seeded: false);

    await opacity.setOpacity(0.35);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getDouble(FrostedGlassOpacity.preferenceKey),
      closeTo(0.35, 0.001),
    );

    opacity.resetForTesting(1.0, seeded: false);
    opacity.seedInitial(
      prefs.getDouble(FrostedGlassOpacity.preferenceKey) ?? 1.0,
    );
    expect(opacity.opacity, closeTo(0.35, 0.001));
  });
}
