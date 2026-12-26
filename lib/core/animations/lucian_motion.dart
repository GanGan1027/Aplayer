import 'dart:async';

import 'package:material_ui/material_ui.dart';

// Interaction motion adapted for Flutter from Lucian UX/UI Prompt elements.
// Keep the source and license lines with the adapted motion.
// - #007 Play–pause morph: MIT License (c) 2026 Seokwoooo
//   https://lucianlabs.dev/uxui-prompt/#007
// - #039 Sliding pill tabs (row reveal timing): MIT License (c) 2026 Seokwoooo
//   https://lucianlabs.dev/uxui-prompt/#039
// - #040 Expanding side rail (label reveal staggering): MIT License (c) 2026 Seokwoooo
//   https://lucianlabs.dev/uxui-prompt/#040
// - #070 Stacking toasts (toast entrance): MIT License (c) 2026 Seokwoooo
//   https://lucianlabs.dev/uxui-prompt/#070
// Source repository: https://github.com/Seokwoooo/lucian-uxui-prompt

/// Motion tokens and reusable animation primitives referenced from Lucian UI.
abstract final class LucianMotion {
  /// `--ux-ease: cubic-bezier(.2,.8,.2,1)`
  static const Curve ease = Cubic(0.2, 0.8, 0.2, 1);

  /// `--ux-spring: cubic-bezier(.34,1.45,.64,1)`
  static const Curve spring = Cubic(0.34, 1.45, 0.64, 1);

  /// Play/pause polygon morph duration from Lucian #007.
  static const Duration morphDuration = Duration(milliseconds: 420);

  /// Button press scale duration from Lucian #007.
  static const Duration pressDuration = Duration(milliseconds: 180);

  /// Pulse loop duration from Lucian #007.
  static const Duration pulseDuration = Duration(milliseconds: 2400);

  /// Song-list row motion from Lucian #039: 550 ms transform, 350 ms opacity,
  /// 45 ms stagger per row.
  static const Duration rowDuration = Duration(milliseconds: 850);
  static const int rowSlideMs = 550;
  static const int rowFadeMs = 350;
  static const int rowStaggerMs = 45;
  static const int maxStaggerRows = 6;

  /// Sidebar/side-rail reveal from Lucian #040.
  static const Duration sidebarRevealDuration = Duration(milliseconds: 500);
  static const Duration sidebarRevealFade = Duration(milliseconds: 350);

  /// Toast entrance from Lucian #070.
  static const Duration toastDuration = Duration(milliseconds: 500);
  static const Duration toastFade = Duration(milliseconds: 350);
}

/// A Miuix play/pause button whose triangle morphs into the pause bars.
///
/// Adapted from Lucian UX/UI Prompt #007. The polygon interpolation, 420 ms
/// morph, 0.92 press shrink and 2.4 s pulse are retained; the 112 px gradient
/// disc is scaled down and mapped to the host Miuix theme.
class LucianPlayPauseButton extends StatefulWidget {
  final bool playing;
  final VoidCallback onPressed;
  final double size;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? pulseColor;
  final bool showPulse;

  const LucianPlayPauseButton({
    super.key,
    required this.playing,
    required this.onPressed,
    this.size = 40,
    required this.backgroundColor,
    required this.foregroundColor,
    this.pulseColor,
    this.showPulse = true,
  });

  @override
  State<LucianPlayPauseButton> createState() => _LucianPlayPauseButtonState();
}

class _LucianPlayPauseButtonState extends State<LucianPlayPauseButton>
    with TickerProviderStateMixin {
  late final AnimationController _morph;
  late final AnimationController _press;
  late final AnimationController _pulse;

  double _from = 0;
  double _to = 0;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _from = _to = widget.playing ? 1 : 0;
    _morph = AnimationController(
      vsync: this,
      duration: LucianMotion.morphDuration,
      value: 1,
    );
    _press = AnimationController(
      vsync: this,
      duration: LucianMotion.pressDuration,
    );
    _pulse = AnimationController(
      vsync: this,
      duration: LucianMotion.pulseDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce != _reduceMotion) {
      _reduceMotion = reduce;
      if (reduce) {
        _press.stop();
        _press.value = 0;
        _from = _to = widget.playing ? 1 : 0;
        _morph.value = 1;
      }
    }
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant LucianPlayPauseButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playing == widget.playing) return;
    _syncPulse();
    if (_reduceMotion) {
      _from = _to = widget.playing ? 1 : 0;
      _morph.value = 1;
      return;
    }
    final current = _shapeAt(_morph.value);
    _from = current;
    _to = widget.playing ? 1 : 0;
    _morph.duration = LucianMotion.morphDuration;
    _morph.forward(from: 0);
  }

  void _syncPulse() {
    if (widget.playing && widget.showPulse && !_reduceMotion) {
      if (!_pulse.isAnimating) _pulse.repeat();
    } else if (_pulse.isAnimating || _pulse.value != 0) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  double _easeOutBack(double x) {
    final d = x - 1;
    return 1 + 2.2 * d * d * d + 1.2 * d * d;
  }

  double _shapeAt(double t) =>
      _from + (_to - _from) * _easeOutBack(t.clamp(0.0, 1.0));

  @override
  void dispose() {
    _morph.dispose();
    _press.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pulseColor =
        widget.pulseColor ?? widget.backgroundColor.withValues(alpha: 0.45);
    final shadowColor = widget.backgroundColor.withValues(alpha: 0.22);

    return Semantics(
      button: true,
      label: widget.playing ? '暂停' : '播放',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          if (!_reduceMotion) _press.forward();
        },
        onTapCancel: () {
          if (!_reduceMotion) _press.reverse();
        },
        onTapUp: (_) {
          if (!_reduceMotion) _press.reverse();
          widget.onPressed();
        },
        child: AnimatedBuilder(
          animation: Listenable.merge([_morph, _press, _pulse]),
          builder: (context, _) {
            final shape = _shapeAt(_morph.value);
            final pressScale = 1 - 0.08 * _press.value;
            final pulseT = LucianMotion.ease.transform(_pulse.value);
            return Transform.scale(
              scale: pressScale,
              child: SizedBox(
                width: widget.size,
                height: widget.size,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    if (_pulse.value > 0)
                      IgnorePointer(
                        child: Transform.scale(
                          scale: 0.9 + 0.6 * pulseT,
                          child: Opacity(
                            opacity: (0.45 * (1 - pulseT)).clamp(0.0, 1.0),
                            child: Container(
                              width: widget.size,
                              height: widget.size,
                              decoration: BoxDecoration(
                                color: pulseColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                    AnimatedContainer(
                      duration: _reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      curve: LucianMotion.ease,
                      width: widget.size,
                      height: widget.size,
                      decoration: BoxDecoration(
                        color: widget.backgroundColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: shadowColor,
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Center(
                        child: CustomPaint(
                          size: Size.square(widget.size * 0.52),
                          painter: _LucianPlayPausePainter(
                            shape: shape,
                            color: widget.foregroundColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LucianPlayPausePainter extends CustomPainter {
  final double shape;
  final Color color;

  const _LucianPlayPausePainter({required this.shape, required this.color});

  // Coordinates are in the 40 × 40 viewBox from Lucian #007.
  static const List<List<List<double>>> _play = [
    [
      [13, 8],
      [22.5, 13.6],
      [22.5, 26.4],
      [13, 32],
    ],
    [
      [22.5, 13.6],
      [32, 20],
      [32, 20],
      [22.5, 26.4],
    ],
  ];

  static const List<List<List<double>>> _pause = [
    [
      [11, 9],
      [17, 9],
      [17, 31],
      [11, 31],
    ],
    [
      [23, 9],
      [29, 9],
      [29, 31],
      [23, 31],
    ],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 40;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * scale
      ..strokeJoin = StrokeJoin.round;

    for (var k = 0; k < 2; k++) {
      final path = Path();
      for (var j = 0; j < 4; j++) {
        final p = _play[k][j];
        final q = _pause[k][j];
        final x = (p[0] + (q[0] - p[0]) * shape) * scale;
        final y = (p[1] + (q[1] - p[1]) * shape) * scale;
        if (j == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _LucianPlayPausePainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.color != color;
}

/// One staggered row for a shared song-list controller.
///
/// Uses the incoming row motion from Lucian #039: a 70 % horizontal slide,
/// 550 ms spring transform and 350 ms opacity fade. The first few rows are
/// staggered by 45 ms; later rows share the last stagger slot.
class LucianStaggeredRow extends StatelessWidget {
  final Animation<double> animation;
  final int index;
  final double direction;
  final Widget child;

  const LucianStaggeredRow({
    super.key,
    required this.animation,
    required this.index,
    required this.direction,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final totalMs = LucianMotion.rowDuration.inMilliseconds;
        final delayMs =
            index.clamp(0, LucianMotion.maxStaggerRows) *
            LucianMotion.rowStaggerMs;
        final slideRaw =
            ((animation.value * totalMs - delayMs) / LucianMotion.rowSlideMs)
                .clamp(0.0, 1.0);
        final fadeRaw =
            ((animation.value * totalMs - delayMs) / LucianMotion.rowFadeMs)
                .clamp(0.0, 1.0);
        final slideT = LucianMotion.spring.transform(slideRaw);
        final fadeT = LucianMotion.ease.transform(fadeRaw).clamp(0.0, 1.0);
        return Opacity(
          opacity: fadeT,
          child: FractionalTranslation(
            translation: Offset((1 - slideT) * direction * 0.7, 0),
            child: child,
          ),
        );
      },
    );
  }
}

/// General reveal used for sidebar cards and toast entrances.
///
/// [beginOffset] is expressed as a fraction of the child size. The slide uses
/// [slideCurve] over [duration]; opacity reaches full strength over
/// [fadeDuration] using [fadeCurve], matching the Lucian #039/#040 timing.
class LucianReveal extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final Duration fadeDuration;
  final Offset beginOffset;
  final double beginScale;
  final Curve slideCurve;
  final Curve fadeCurve;

  const LucianReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = LucianMotion.sidebarRevealDuration,
    this.fadeDuration = LucianMotion.sidebarRevealFade,
    this.beginOffset = Offset.zero,
    this.beginScale = 1,
    this.slideCurve = LucianMotion.spring,
    this.fadeCurve = LucianMotion.ease,
  });

  @override
  State<LucianReveal> createState() => _LucianRevealState();
}

class _LucianRevealState extends State<LucianReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _delayTimer;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce != _reduceMotion) {
      _reduceMotion = reduce;
      if (reduce) {
        _delayTimer?.cancel();
        _controller.value = 1;
      }
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final raw = _controller.value;
        final slideT = widget.slideCurve.transform(raw);
        final fadeFraction = widget.duration.inMicroseconds == 0
            ? 1.0
            : (widget.fadeDuration.inMicroseconds /
                      widget.duration.inMicroseconds)
                  .clamp(0.0, 1.0);
        final fadeT = fadeFraction >= 1
            ? widget.fadeCurve.transform(raw)
            : Interval(0, fadeFraction, curve: widget.fadeCurve).transform(raw);
        final scale =
            widget.beginScale +
            (1 - widget.beginScale) * slideT.clamp(0.0, 1.0);
        return Opacity(
          opacity: fadeT.clamp(0.0, 1.0),
          child: FractionalTranslation(
            translation: Offset(
              widget.beginOffset.dx * (1 - slideT),
              widget.beginOffset.dy * (1 - slideT),
            ),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );
  }
}
