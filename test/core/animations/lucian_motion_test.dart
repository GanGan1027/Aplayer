import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:md3music/core/animations/lucian_motion.dart';

Widget _host(Widget child) => MediaQuery(
  data: const MediaQueryData(),
  child: Directionality(textDirection: TextDirection.ltr, child: child),
);

void main() {
  testWidgets('LucianPlayPauseButton exposes play/pause and fires once', (
    tester,
  ) async {
    var taps = 0;

    await tester.pumpWidget(
      _host(
        Center(
          child: LucianPlayPauseButton(
            playing: false,
            onPressed: () => taps++,
            backgroundColor: const Color(0xFF3482FF),
            foregroundColor: const Color(0xFFFFFFFF),
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('播放'), findsOneWidget);
    await tester.tap(find.byType(LucianPlayPauseButton));
    await tester.pump(const Duration(milliseconds: 100));
    expect(taps, 1);

    await tester.pumpWidget(
      _host(
        Center(
          child: LucianPlayPauseButton(
            playing: true,
            onPressed: () => taps++,
            backgroundColor: const Color(0xFF3482FF),
            foregroundColor: const Color(0xFFFFFFFF),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.bySemanticsLabel('暂停'), findsOneWidget);
  });

  testWidgets('LucianReveal settles fully visible after its delay', (
    tester,
  ) async {
    const key = ValueKey('reveal-child');

    await tester.pumpWidget(
      _host(
        Center(
          child: LucianReveal(
            delay: const Duration(milliseconds: 45),
            duration: const Duration(milliseconds: 500),
            fadeDuration: const Duration(milliseconds: 350),
            beginOffset: const Offset(-0.08, 0),
            child: const SizedBox(key: key, width: 100, height: 40),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    final opacity = tester.widget<Opacity>(
      find.ancestor(of: find.byKey(key), matching: find.byType(Opacity)),
    );
    expect(opacity.opacity, 1.0);
  });

  testWidgets('reduced motion skips the reveal animation', (tester) async {
    const key = ValueKey('reveal-child-reduced');

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: LucianReveal(
            duration: const Duration(seconds: 5),
            beginOffset: const Offset(-1, 0),
            child: const SizedBox(key: key, width: 100, height: 40),
          ),
        ),
      ),
    );
    await tester.pump();

    final opacity = tester.widget<Opacity>(
      find.ancestor(of: find.byKey(key), matching: find.byType(Opacity)),
    );
    expect(opacity.opacity, 1.0);
  });
}
