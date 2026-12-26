import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:md3music/core/theme/miuix_theme_bridge.dart';

void main() {
  test('light Material theme is mapped onto the Miuix palette', () {
    final adapted = MiuixThemeBridge.adaptMaterialTheme(
      ThemeData.light(),
      brightness: Brightness.light,
    );
    final expected = mx.MiuixThemeData.light().colors;

    expect(adapted.brightness, Brightness.light);
    expect(adapted.colorScheme.primary, expected.primary);
    expect(adapted.colorScheme.surface, expected.surface);
    expect(adapted.scaffoldBackgroundColor, expected.surface);
    expect(adapted.navigationBarTheme.backgroundColor, expected.background);
    expect(adapted.navigationBarTheme.labelBehavior, isNotNull);
  });

  test('dark Material theme is mapped onto the Miuix palette', () {
    final adapted = MiuixThemeBridge.adaptMaterialTheme(
      ThemeData.dark(),
      brightness: Brightness.dark,
    );
    final expected = mx.MiuixThemeData.dark().colors;

    expect(adapted.brightness, Brightness.dark);
    expect(adapted.colorScheme.primary, expected.primary);
    expect(adapted.colorScheme.surface, expected.surface);
    expect(adapted.scaffoldBackgroundColor, expected.surface);
  });

  testWidgets('wrap() exposes MiuixTheme to descendants', (tester) async {
    late mx.MiuixThemeData seen;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Theme(
            data: ThemeData.light(),
            child: Builder(
              builder: (context) => MiuixThemeBridge.wrap(
                context,
                Builder(
                  builder: (inner) {
                    seen = mx.MiuixTheme.of(inner);
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(seen.brightness, Brightness.light);
    expect(seen.colors.primary, mx.MiuixThemeData.light().colors.primary);
  });
}
