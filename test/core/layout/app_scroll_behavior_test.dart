import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:md3music/core/layout/app_scroll_behavior.dart';

void main() {
  testWidgets('Android 滚动不再套 StretchingOverscrollIndicator', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android, useMaterial3: true),
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(
          body: ListView(children: const [SizedBox(height: 2000)]),
        ),
      ),
    );

    expect(find.byType(StretchingOverscrollIndicator), findsNothing);
    expect(find.byType(GlowingOverscrollIndicator), findsNothing);
  });
}
