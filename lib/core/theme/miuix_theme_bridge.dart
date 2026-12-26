// ignore: deprecated_member_use
import 'package:flutter/material.dart' as fm;
import 'package:flutter_miuix/miuix.dart' as mx;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

/// 把 flutter_miuix（HyperOS / MIUI 设计语言）接入现有 material_ui 应用：
/// - 给所有页面提供 [mx.MiuixTheme]；
/// - 把 Miuix 配色映射到 material_ui 的 [ThemeData]，旧页面也会变 HyperOS 配色；
/// - 给 Miuix 内部依赖的 Flutter Material（主题文本选择等）提供最小 Theme 壳。
///
/// 说明：`material_ui` 是 Flutter 新版独立 Material 包，与 SDK 的
/// `package:flutter/material.dart` 是两套类型。因此这里分别处理：
/// 导入时用别名 `fm` 指 SDK Material，仅用于包裹 Miuix 组件需要的 Theme；
/// 应用的主题仍由 material_ui 的 ThemeData 控制。
class MiuixThemeBridge {
  MiuixThemeBridge._();

  /// 默认名称兼容旧调用：无 seed 时保持 Miuix 默认色；传入 seed 时由同一枚
  /// 种子色派生整套 Miuix 配色（与 Material 的 ColorScheme.fromSeed 同源）。
  static mx.MiuixThemeData dataFor(Brightness brightness, {Color? seed}) {
    final bool dark = brightness == Brightness.dark;
    final mx.MiuixThemeData base = dark
        ? mx.MiuixThemeData.dark()
        : mx.MiuixThemeData.light();
    if (seed == null) return base;
    final colors = mx.miuixColorsFromSeed(seed: seed, dark: dark);
    return base.copyWith(colors: colors);
  }

  /// 把 Miuix 配色注入 material_ui 主题。
  static ThemeData adaptMaterialTheme(
    ThemeData base, {
    required Brightness brightness,
    Color? seedColor,
  }) {
    final mxData = dataFor(
      brightness,
      seed: seedColor ?? base.colorScheme.primary,
    );
    final c = mxData.colors;
    final baseScheme = base.colorScheme;

    // 用户启用自定义背景图时，主题的原生 surface 已被置为透明以透出壁纸。
    // 此时保留透明表面，只替换主色/强调色，避免破坏背景图功能。
    final preserveSurfaces =
        base.scaffoldBackgroundColor == Colors.transparent ||
        baseScheme.surface == Colors.transparent;

    final surface = preserveSurfaces ? baseScheme.surface : c.surface;
    final onSurface = preserveSurfaces ? baseScheme.onSurface : c.onSurface;
    final scheme = baseScheme.copyWith(
      brightness: brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.primaryContainer,
      onPrimaryContainer: c.onPrimaryContainer,
      secondary: c.secondary,
      onSecondary: c.onSecondary,
      secondaryContainer: c.secondaryContainer,
      onSecondaryContainer: c.onSecondaryContainer,
      tertiary: c.primary,
      onTertiary: c.onPrimary,
      tertiaryContainer: c.tertiaryContainer,
      onTertiaryContainer: c.onTertiaryContainer,
      error: c.error,
      onError: c.onError,
      errorContainer: c.errorContainer,
      onErrorContainer: c.onErrorContainer,
      surface: surface,
      onSurface: onSurface,
      surfaceContainerLowest: preserveSurfaces
          ? baseScheme.surfaceContainerLowest
          : c.surface,
      surfaceContainerLow: preserveSurfaces
          ? baseScheme.surfaceContainerLow
          : c.surfaceContainer,
      surfaceContainer: preserveSurfaces
          ? baseScheme.surfaceContainer
          : c.surfaceContainer,
      surfaceContainerHigh: preserveSurfaces
          ? baseScheme.surfaceContainerHigh
          : c.surfaceContainerHigh,
      surfaceContainerHighest: preserveSurfaces
          ? baseScheme.surfaceContainerHighest
          : c.surfaceContainerHighest,
      onSurfaceVariant: preserveSurfaces
          ? baseScheme.onSurfaceVariant
          : c.onSurfaceSecondary,
      outline: c.outline,
      outlineVariant: c.dividerLine,
      shadow: Colors.black,
      scrim: c.windowDimming,
      inverseSurface: c.onSurface,
      onInverseSurface: c.surface,
      inversePrimary: c.primaryContainer,
    );

    final textTheme = base.textTheme.apply(
      bodyColor: onSurface,
      displayColor: onSurface,
    );
    final primaryTextTheme = base.primaryTextTheme.apply(
      bodyColor: c.onPrimary,
      displayColor: c.onPrimary,
    );

    final appBarTheme = base.appBarTheme.copyWith(
      backgroundColor: preserveSurfaces
          ? base.appBarTheme.backgroundColor
          : c.surface,
      foregroundColor: onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: (base.appBarTheme.titleTextStyle ?? textTheme.titleLarge)
          ?.copyWith(color: onSurface, fontWeight: FontWeight.w600),
    );

    final navBarTheme = base.navigationBarTheme.copyWith(
      backgroundColor: preserveSurfaces
          ? base.navigationBarTheme.backgroundColor
          : c.background,
      surfaceTintColor: Colors.transparent,
      indicatorColor: c.primary.withValues(alpha: 0.14),
      elevation: 0,
      height: 64,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStatePropertyAll<IconThemeData>(
        IconThemeData(color: c.onSurfaceVariantActions, size: 25),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? c.primary : c.onSurfaceVariantSummary,
        );
      }),
    );

    final bottomSheetTheme = base.bottomSheetTheme.copyWith(
      backgroundColor: preserveSurfaces
          ? base.bottomSheetTheme.backgroundColor
          : c.background,
      modalBackgroundColor: preserveSurfaces
          ? base.bottomSheetTheme.modalBackgroundColor
          : c.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    );

    final dialogTheme = base.dialogTheme.copyWith(
      backgroundColor: preserveSurfaces
          ? base.dialogTheme.backgroundColor
          : c.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(32)),
      ),
      titleTextStyle: textTheme.titleLarge?.copyWith(
        color: onSurface,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: preserveSurfaces
            ? baseScheme.onSurfaceVariant
            : c.onSurfaceSecondary,
      ),
    );

    final inputDecorationTheme = base.inputDecorationTheme.copyWith(
      filled: true,
      fillColor: c.surfaceContainerHighest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: c.error, width: 1.5),
      ),
      hintStyle: TextStyle(color: c.onSurfaceSecondary, fontSize: 15),
    );

    final cardTheme = base.cardTheme.copyWith(
      color: preserveSurfaces ? base.cardTheme.color : c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
    );

    final snackBarTheme = base.snackBarTheme.copyWith(
      backgroundColor: c.onSurface,
      contentTextStyle: TextStyle(color: c.surface, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(18)),
      ),
    );

    final popupMenuTheme = base.popupMenuTheme.copyWith(
      color: c.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      elevation: 2,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(18)),
      ),
    );

    final dividerTheme = base.dividerTheme.copyWith(
      color: c.dividerLine,
      thickness: 0.6,
    );

    final selectionTheme = base.textSelectionTheme.copyWith(
      cursorColor: c.primary,
      selectionColor: c.primary.withValues(alpha: 0.22),
      selectionHandleColor: c.primary,
    );

    return base.copyWith(
      colorScheme: scheme,
      brightness: brightness,
      scaffoldBackgroundColor: preserveSurfaces
          ? base.scaffoldBackgroundColor
          : c.surface,
      canvasColor: preserveSurfaces ? base.canvasColor : c.surface,
      cardColor: preserveSurfaces ? base.cardColor : c.surfaceContainer,
      dividerColor: c.dividerLine,
      textTheme: textTheme,
      primaryTextTheme: primaryTextTheme,
      iconTheme: base.iconTheme.copyWith(color: onSurface),
      primaryIconTheme: base.primaryIconTheme.copyWith(color: c.onPrimary),
      appBarTheme: appBarTheme,
      navigationBarTheme: navBarTheme,
      bottomSheetTheme: bottomSheetTheme,
      dialogTheme: dialogTheme,
      inputDecorationTheme: inputDecorationTheme,
      cardTheme: cardTheme,
      snackBarTheme: snackBarTheme,
      popupMenuTheme: popupMenuTheme,
      dividerTheme: dividerTheme,
      textSelectionTheme: selectionTheme,
    );
  }

  /// 在 MaterialApp.builder 最外层包裹主题。必须位于 Navigator 之上，
  /// 这样所有路由、对话框与 BottomSheet 都能读取到 MiuixTheme。
  static Widget wrap(BuildContext context, Widget child) {
    final materialTheme = Theme.of(context);
    final brightness = materialTheme.brightness;
    // 用户选择的种子色已经写入 Material colorScheme.primary；MiuixTheme 必须
    // 用同一颜色重新派生，否则设置图标等 Miuix 组件仍会使用默认蓝色。
    final data = dataFor(brightness, seed: materialTheme.colorScheme.primary);
    final c = data.colors;
    final flutterScheme = fm.ColorScheme.fromSeed(
      seedColor: c.primary,
      brightness: brightness,
      surface: c.surface,
    );
    final flutterTheme = fm.ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: flutterScheme,
      scaffoldBackgroundColor: c.surface,
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
    );
    final statusStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: brightness == Brightness.dark
          ? Brightness.light
          : Brightness.dark,
      statusBarBrightness: brightness,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: brightness == Brightness.dark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: statusStyle,
      child: mx.MiuixTheme(
        data: data,
        child: fm.Theme(
          data: flutterTheme,
          child: fm.Material(type: fm.MaterialType.transparency, child: child),
        ),
      ),
    );
  }
}
