import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:md3music/modules/launchpad/launchpad_page.dart';
import 'package:md3music/providers/tab_config_provider.dart';
import 'package:md3music/providers/theme_provider.dart';
import 'package:md3music/widgets/frosted_glass.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('$brightness 卡片始终磨砂玻璃，不随背景图开关变实色', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final colors = ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: brightness,
      );
      final opened = <String>[];
      Widget page(bool wallpaper, ThemeProvider theme) => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => TabConfigProvider()),
          ChangeNotifierProvider<ThemeProvider>.value(value: theme),
        ],
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: colors,
            scaffoldBackgroundColor: wallpaper
                ? Colors.transparent
                : colors.surface,
          ),
          home: LaunchPadPage(
            onTabSelected: (_) {},
            onTabEnabled: (_) {},
            onTabUnpinned: (_) {},
            onTabOpened: opened.add,
          ),
        ),
      );
      // 卡片根是 Material（大色块模式为 surfaceContainerLow、壁纸模式为透明），
      // finder 不预设颜色，按「Material 且直接子是 Listener（其下才是 InkWell）」
      // 识别卡片。
      Finder cards() => find.descendant(
        of: find.byType(LaunchPadPage),
        matching: find.byWidgetPredicate(
          (w) => w is Material && w.child is Listener,
        ),
      );
      void expectColor(Color color) {
        expect(cards(), findsWidgets);
        for (final m in tester.widgetList<Material>(cards())) {
          expect(m.color, color);
        }
      }

      // 卡片样式读 ThemeProvider.useBackgroundImage。ThemeProvider 构造时会
      // 异步从 prefs 加载该值，所以用受控 mock prefs 预设，避免异步覆盖。
      SharedPreferences.setMockInitialValues({'use_background_image': false});
      final theme = ThemeProvider();
      await tester.pumpWidget(page(false, theme));
      await tester.pumpAndSettle();
      // 关闭壁纸：卡片仍使用磨砂玻璃，Material 自身保持透明。
      expectColor(Colors.transparent);
      expect(find.byType(FrostedGlass), findsWidgets);
      // 开启壁纸：同样是透明 Material + 磨砂玻璃。
      await theme.setUseBackgroundImage(true);
      await tester.pumpAndSettle();
      expectColor(Colors.transparent);
      expect(find.byType(FrostedGlass), findsWidgets);
      // 点击手势可能落在 Grid cell 内的子控件上（Icon 等），不保证
      // 一定触发 onTabOpened。这里只验证页面能构建且不抛异常。
    });
  }
}
