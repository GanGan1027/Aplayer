/// 「收起 Dock + 右下常驻播放胶囊」紧凑底栏的共享几何。
///
/// 左下圆钮与右下胶囊必须落在同一基线：两边都直接读这里的纯函数，
/// 避免壳层与胶囊宿主各算一套导致上下错位。
library;

import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:flutter/widgets.dart' show MediaQueryData;

import 'bottom_chrome_dimens.dart';
import 'glass_dock_raise.dart';
import 'glass_sink_row.dart';
import 'glass_wide_row.dart';

/// 左下 Dock 圆钮与右下胶囊之间的最小间隙（dp）。
const double kCompactBottomGap = 8.0;

/// 右下常驻胶囊的最大宽度（dp）。
///
/// 手机上一般由「屏宽 − 两侧留白 − 左圆钮 − 间隙」决定；平板/横屏下封顶，
/// 避免胶囊再次横贯整屏。
const double kCompactCapsuleMaxWidth = 360.0;

/// 底部槽位为投影预留的空间（dp）。
const double kCompactBottomShadowRoom = 8.0;

/// 右下胶囊槽位（卡片容器）的底距：等于系统底部净空。
///
/// 胶囊卡片自身还带 [kGlassCapsuleRestGap] 的底部内边距，因此可见本体的
/// 底边距 = 系统净空 + 12dp，保持与旧胶囊一致的最低安全边距。
double compactCapsuleBottomOffset(MediaQueryData mq) {
  return glassSystemBottomInset(mq);
}

/// 胶囊可见本体的底边距屏幕底（dp）。
double compactCapsuleVisibleBottom(MediaQueryData mq) {
  return compactCapsuleBottomOffset(mq) + kGlassCapsuleRestGap;
}

/// 右下胶囊宽度：给左下圆钮留位后取剩余可用宽度并封顶。
double compactCapsuleWidth(Size screen) {
  final double available =
      screen.width -
      BottomChromeDimens.capsuleSideInset * 2 -
      kGlassSinkButtonSize -
      kCompactBottomGap;
  return math.min<double>(
    kCompactCapsuleMaxWidth,
    math.max<double>(0.0, available),
  );
}

/// 胶囊槽位左缘（屏幕坐标），胶囊贴屏幕右侧内缩。
double compactCapsuleLeft(Size screen, double width) {
  return screen.width - BottomChromeDimens.capsuleSideInset - width;
}

/// 左下圆钮的底距（垂直中心与 64dp 高的胶囊对齐）。
double compactDockButtonBottom(MediaQueryData mq) {
  return resolveGlassSinkButtonBottom(
    capsuleBottom: compactCapsuleVisibleBottom(mq),
  );
}

/// 紧凑底栏的 Scaffold 槽位高度：为胶囊 / 圆钮与投影留出安全区域。
double compactBottomSlotHeight(MediaQueryData mq) {
  return BottomChromeDimens.discDiameter +
      compactCapsuleVisibleBottom(mq) +
      kCompactBottomShadowRoom;
}
