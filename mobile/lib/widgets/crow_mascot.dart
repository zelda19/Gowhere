import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

enum CrowMood { idle, thinking, happy, sleepy }

class CrowMarkIcon extends StatelessWidget {
  const CrowMarkIcon({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: size,
        child: const CustomPaint(painter: _CrowMarkPainter()),
      ),
    );
  }
}

class CrowMascot extends StatefulWidget {
  const CrowMascot({
    super.key,
    this.size = 136,
    this.mood = CrowMood.idle,
    this.interactive = true,
  });

  final double size;
  final CrowMood mood;
  final bool interactive;

  @override
  State<CrowMascot> createState() => _CrowMascotState();
}

class _CrowMascotState extends State<CrowMascot> with TickerProviderStateMixin {
  static const Duration _ambientDuration = Duration(milliseconds: 12000);
  static const Duration _actionDuration = Duration(milliseconds: 850);

  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: _ambientDuration,
  );
  late final AnimationController _action = AnimationController(
    vsync: this,
    duration: _actionDuration,
  );

  bool _disableAnimations = false;
  bool _isPetting = false;
  bool _staticPetActive = false;
  Timer? _staticPetTimer;

  @override
  void initState() {
    super.initState();
    _action.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _isPetting = false);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable = MediaQuery.disableAnimationsOf(context);
    if (disable == _disableAnimations && (_ambient.isAnimating || disable)) {
      return;
    }
    _disableAnimations = disable;
    _syncAmbientTicker();
  }

  @override
  void didUpdateWidget(covariant CrowMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mood != widget.mood) {
      if (widget.mood == CrowMood.happy && !_disableAnimations && !_isPetting) {
        _action.forward(from: 0);
      }
      _syncAmbientTicker();
    }
  }

  void _syncAmbientTicker() {
    if (_disableAnimations) {
      _ambient.stop();
      _ambient.value = 0;
      _action.stop();
      _action.value = 0;
      _isPetting = false;
      return;
    }
    _staticPetTimer?.cancel();
    _staticPetActive = false;
    if (!_ambient.isAnimating) {
      _ambient.repeat();
    }
  }

  @override
  void dispose() {
    _staticPetTimer?.cancel();
    _ambient.dispose();
    _action.dispose();
    super.dispose();
  }

  void _petCrow() {
    if (!widget.interactive) return;
    HapticFeedback.lightImpact();

    if (_disableAnimations) {
      _staticPetTimer?.cancel();
      setState(() => _staticPetActive = true);
      _staticPetTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _staticPetActive = false);
      });
      return;
    }

    if (_isPetting) return;
    setState(() => _isPetting = true);
    _action.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.size * (648.0 / 790.0);
    final art = RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: height,
        child: AnimatedBuilder(
          animation: Listenable.merge([_ambient, _action]),
          builder: (context, _) {
            final petting = _isPetting || _staticPetActive;
            final hopping =
                _action.isAnimating || (_action.value > 0 && _isPetting);
            return CustomPaint(
              painter: _CrowMascotPainter(
                mood: widget.mood,
                ambient: _disableAnimations ? 0 : _ambient.value,
                action: _disableAnimations ? 0 : (hopping ? _action.value : 0),
                isPetting: petting,
                reducedMotion: _disableAnimations,
              ),
            );
          },
        ),
      ),
    );

    if (!widget.interactive) return art;
    return Semantics(
      button: true,
      label: 'Pet the crow',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _petCrow,
        child: art,
      ),
    );
  }
}

class _CrowPaths {
  static final Path ground = Path()
    ..addOval(
      Rect.fromCenter(center: const Offset(450, 700), width: 572, height: 34),
    );

  static final Path sparkleLarge = Path()
    ..moveTo(738, 157)
    ..relativeQuadraticBezierTo(5, -15, 10, 0)
    ..relativeQuadraticBezierTo(6, 30, 28, 37)
    ..relativeQuadraticBezierTo(13, 5, 0, 10)
    ..relativeQuadraticBezierTo(-22, 7, -28, 37)
    ..relativeQuadraticBezierTo(-5, 15, -10, 0)
    ..relativeQuadraticBezierTo(-6, -30, -28, -37)
    ..relativeQuadraticBezierTo(-13, -5, 0, -10)
    ..relativeQuadraticBezierTo(22, -7, 28, -37)
    ..close();

  static final Path sparkleSmall = Path()
    ..moveTo(792, 135)
    ..relativeQuadraticBezierTo(3, -8, 6, 0)
    ..relativeQuadraticBezierTo(3, 16, 15, 20)
    ..relativeQuadraticBezierTo(7, 3, 0, 6)
    ..relativeQuadraticBezierTo(-12, 4, -15, 20)
    ..relativeQuadraticBezierTo(-3, 8, -6, 0)
    ..relativeQuadraticBezierTo(-3, -16, -15, -20)
    ..relativeQuadraticBezierTo(-7, -3, 0, -6)
    ..relativeQuadraticBezierTo(12, -4, 15, -20)
    ..close();

  static final Path zzz = Path()
    ..moveTo(704, 213)
    ..relativeLineTo(31, -6)
    ..relativeLineTo(-23, 40)
    ..relativeLineTo(32, -5)
    ..relativeMoveTo(3, -98)
    ..relativeLineTo(43, -8)
    ..relativeLineTo(-30, 53)
    ..relativeLineTo(44, -7);

  static final Path hearts = Path()
    ..moveTo(781, 162)
    ..relativeCubicTo(-36, -38, -83, 16, 2, 56)
    ..relativeCubicTo(11, -6, 68, -57, 30, -68)
    ..relativeQuadraticBezierTo(-18, -5, -32, 12)
    ..close()
    ..moveTo(822, 118)
    ..relativeCubicTo(-24, -18, -47, 16, 5, 34)
    ..relativeCubicTo(34, -29, 14, -55, -5, -34)
    ..close();

  static final Path tail = Path()
    ..moveTo(383, 534)
    ..quadraticBezierTo(256, 610, 159, 681)
    ..relativeQuadraticBezierTo(-2, 2, 2, 3)
    ..relativeCubicTo(93, 36, 185, 11, 255, 6)
    ..close();

  static final Path farLegFill = Path()
    ..moveTo(607, 661)
    ..relativeLineTo(51, 20)
    ..relativeLineTo(10, -16)
    ..relativeLineTo(-37, -34)
    ..close();

  static final Path farLegStroke = Path()
    ..moveTo(653, 690)
    ..relativeQuadraticBezierTo(27, -34, 27, -82)
    ..relativeMoveTo(-16, 67)
    ..relativeQuadraticBezierTo(26, -19, 42, -50);

  static final Path body = Path()
    ..moveTo(354, 432)
    ..relativeCubicTo(-2, -71, 60, -117, 185, -100)
    ..relativeQuadraticBezierTo(115, 2, 111, 75)
    ..relativeCubicTo(-1, 37, 39, 61, 33, 135)
    ..relativeCubicTo(-4, 58, -34, 114, -79, 136)
    ..relativeCubicTo(-41, 24, -163, 35, -249, 13)
    ..relativeCubicTo(-66, -17, -94, -165, -1, -259)
    ..close();

  static final Path head = Path()
    ..moveTo(354, 434)
    ..relativeLineTo(3, -50)
    ..relativeQuadraticBezierTo(-13, 5, -23, 4)
    ..relativeQuadraticBezierTo(-2, 0, 0, -3)
    ..relativeCubicTo(33, -51, 34, -98, 70, -138)
    ..relativeQuadraticBezierTo(42, -53, 118, -47)
    ..relativeCubicTo(67, 8, 115, 36, 129, 84)
    ..relativeLineTo(-1, 124)
    ..relativeQuadraticBezierTo(0, 16, 5, 27)
    ..relativeCubicTo(-29, 66, -214, 80, -301, -1)
    ..close();

  static final Path crest = Path()
    ..moveTo(404, 247)
    ..relativeLineTo(-22, -4)
    ..relativeQuadraticBezierTo(-6, -1, -1, -5)
    ..relativeQuadraticBezierTo(32, -25, 71, -27)
    ..relativeQuadraticBezierTo(-12, -10, -15, -22)
    ..relativeQuadraticBezierTo(-1, -4, 4, -2)
    ..relativeQuadraticBezierTo(30, 7, 81, 13)
    ..relativeLineTo(-38, 64)
    ..close();

  static final Path lowerJaw = Path()
    ..moveTo(604, 378)
    ..relativeQuadraticBezierTo(15, 45, 47, 29)
    ..relativeQuadraticBezierTo(41, -15, 105, -21)
    ..relativeLineTo(-22, -23)
    ..close();

  static final Path upperBill = Path()
    ..moveTo(603, 374)
    ..relativeCubicTo(0, -16, 18, -97, 46, -90)
    ..relativeCubicTo(32, 8, 103, 52, 108, 100)
    ..relativeQuadraticBezierTo(0, 3, -3, 2)
    ..relativeQuadraticBezierTo(-48, -8, -141, -4)
    ..relativeQuadraticBezierTo(-11, 1, -10, -8)
    ..close();

  static final Path happyEye = Path()
    ..moveTo(496, 327)
    ..relativeQuadraticBezierTo(38, -58, 76, 0);

  static final Path sleepEye = Path()
    ..moveTo(496, 318)
    ..relativeQuadraticBezierTo(38, 34, 76, -1);

  static final Path wing = Path()
    ..moveTo(426, 430)
    ..relativeCubicTo(-70, -44, -168, 88, -188, 180)
    ..relativeQuadraticBezierTo(-2, 6, 5, 4)
    ..relativeLineTo(26, -6)
    ..relativeLineTo(-31, 40)
    ..relativeLineTo(88, 15)
    ..relativeCubicTo(127, -20, 222, -190, 100, -233)
    ..close();

  static final Path wingStripe = Path()
    ..moveTo(426, 430)
    ..relativeCubicTo(114, 31, 57, 192, -96, 224)
    ..relativeCubicTo(127, -42, 193, -179, 96, -224)
    ..close();

  static final Path foot = Path()
    ..moveTo(525, 705)
    ..relativeQuadraticBezierTo(29, -46, 36, -84)
    ..relativeMoveTo(-25, 64)
    ..relativeLineTo(-14, -64);

  // App mark paths from CrowFocus icon.svg (viewBox 320 144 450 450).
  static final Path markHead = Path()
    ..moveTo(354, 432)
    ..relativeLineTo(3, -48)
    ..relativeQuadraticBezierTo(-12, 5, -24, 4)
    ..relativeCubicTo(34, -51, 36, -102, 71, -141)
    ..relativeLineTo(-25, -5)
    ..relativeQuadraticBezierTo(31, -27, 73, -31)
    ..relativeQuadraticBezierTo(-12, -10, -15, -25)
    ..relativeCubicTo(67, 17, 190, 7, 214, 98)
    ..relativeLineTo(-1, 123)
    ..relativeQuadraticBezierTo(0, 18, 18, 52)
    ..relativeCubicTo(23, 61, -52, 101, -165, 101)
    ..relativeCubicTo(-93, 0, -158, -53, -149, -128)
    ..close();

  static final Path markLowerJaw = Path()
    ..moveTo(604, 378)
    ..relativeLineTo(46, 29)
    ..relativeQuadraticBezierTo(42, -15, 107, -21)
    ..relativeLineTo(-21, -20)
    ..close();

  static final Path markUpperBill = Path()
    ..moveTo(603, 374)
    ..relativeCubicTo(0, -16, 18, -97, 46, -90)
    ..relativeCubicTo(32, 8, 103, 52, 108, 102)
    ..relativeQuadraticBezierTo(-48, -8, -144, -4)
    ..relativeQuadraticBezierTo(-11, 1, -10, -8)
    ..close();
}

class _CrowMarkPainter extends CustomPainter {
  const _CrowMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 450.0, size.height / 450.0);
    final dx = (size.width - 450.0 * scale) / 2.0 - 320.0 * scale;
    final dy = (size.height - 450.0 * scale) / 2.0 - 144.0 * scale;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);

    canvas.drawPath(_CrowPaths.markHead, Paint()..color = const Color(0xFF111216));
    canvas.drawCircle(
      const Offset(534, 317),
      49,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      const Offset(534, 317),
      37.5,
      Paint()..color = const Color(0xFF010103),
    );
    canvas.drawPath(
      _CrowPaths.markLowerJaw,
      Paint()..color = const Color(0xFF0C0D10),
    );
    canvas.drawPath(
      _CrowPaths.markUpperBill,
      Paint()..color = const Color(0xFF2D2F36),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CrowMarkPainter oldDelegate) => false;
}

class _CrowMascotPainter extends CustomPainter {
  const _CrowMascotPainter({
    required this.mood,
    required this.ambient,
    required this.action,
    required this.isPetting,
    required this.reducedMotion,
  });

  final CrowMood mood;
  final double ambient;
  final double action;
  final bool isPetting;
  final bool reducedMotion;

  static const Color _ground = Color(0xFFE9E8E4);
  static const Color _ink = Color(0xFF111216);
  static const Color _pupil = Color(0xFF010103);
  static const Color _leg = Color(0xFF404145);
  static const Color _jaw = Color(0xFF0C0D10);
  static const Color _bill = Color(0xFF2D2F36);
  static const Color _sparkle = Color(0xFFFFBB25);
  static const Color _zzz = Color(0xFF5E6678);
  static const Color _heart = Color(0xFFF17768);

  double _degToRad(double deg) => deg * math.pi / 180.0;

  void _withPivot(
    Canvas canvas,
    Offset pivot, {
    double translateX = 0,
    double translateY = 0,
    double rotateDeg = 0,
    double scaleX = 1,
    double scaleY = 1,
    required VoidCallback draw,
  }) {
    canvas.save();
    canvas.translate(pivot.dx + translateX, pivot.dy + translateY);
    if (rotateDeg != 0) canvas.rotate(_degToRad(rotateDeg));
    if (scaleX != 1 || scaleY != 1) canvas.scale(scaleX, scaleY);
    canvas.translate(-pivot.dx, -pivot.dy);
    draw();
    canvas.restore();
  }

  double _breathWave() {
    // 3 cycles per 12s ambient loop (~4s period, matching CrowFocus 3.9s).
    final phase = (ambient * 3.0) % 1.0;
    return (1.0 - math.cos(phase * 2.0 * math.pi)) * 0.5;
  }

  double _blinkScaleY() {
    // 2 cycles per 12s ambient loop (6s period with double blink).
    final t = (ambient * 2.0) % 1.0;
    double dip(double start, double peak, double end) {
      if (t <= start || t >= end) return 1.0;
      if (t < peak) {
        return 1.0 - 0.93 * ((t - start) / (peak - start));
      }
      return 0.07 + 0.93 * ((t - peak) / (end - peak));
    }

    return math.min(
      dip(0.34, 0.355, 0.37),
      math.min(dip(0.87, 0.885, 0.90), dip(0.93, 0.945, 0.96)),
    );
  }

  double _curiousDeg() {
    final t = ambient;
    if (t < 0.34) return 0;
    if (t < 0.38) return -6.0 * ((t - 0.34) / 0.04);
    if (t < 0.50) return -6.0;
    if (t < 0.54) return -6.0 * (1.0 - (t - 0.50) / 0.04);
    if (t < 0.78) return 0;
    if (t < 0.82) return 4.0 * ((t - 0.78) / 0.04);
    if (t < 0.89) return 4.0;
    if (t < 0.94) return 4.0 * (1.0 - (t - 0.89) / 0.05);
    return 0;
  }

  double _farLegTapDeg() {
    // Periodic double tap during idle.
    final t = ambient;
    double pulse(double start, double peak, double end) {
      if (t <= start || t >= end) return 0;
      if (t < peak) return -14.0 * ((t - start) / (peak - start));
      return -14.0 * (1.0 - (t - peak) / (end - peak));
    }

    return pulse(0.72, 0.755, 0.79) + pulse(0.79, 0.825, 0.86);
  }

  ({double dy, double sx, double sy, double deg}) _hopTransform(double t) {
    if (t <= 0 || t >= 1) {
      return (dy: 0, sx: 1, sy: 1, deg: 0);
    }
    if (t < 0.14) {
      final p = Curves.easeOut.transform(t / 0.14);
      return (dy: 0, sx: 1 + 0.06 * p, sy: 1 - 0.12 * p, deg: 0);
    }
    if (t < 0.42) {
      final p = Curves.easeOut.transform((t - 0.14) / 0.28);
      return (
        dy: -104 * p,
        sx: 1.06 - 0.06 * p,
        sy: 0.88 + 0.12 * p,
        deg: -5 * p,
      );
    }
    if (t < 0.71) {
      final p = Curves.easeIn.transform((t - 0.42) / 0.29);
      return (
        dy: -104 * (1 - p),
        sx: 1 + 0.08 * p,
        sy: 1 - 0.12 * p,
        deg: -5 * (1 - p),
      );
    }
    if (t < 0.86) {
      final p = (t - 0.71) / 0.15;
      return (dy: 0, sx: 1.08 - 0.10 * p, sy: 0.88 + 0.16 * p, deg: 0);
    }
    final p = (t - 0.86) / 0.14;
    return (dy: 0, sx: 0.98 + 0.02 * p, sy: 1.04 - 0.04 * p, deg: 0);
  }

  double _doubleWave(double t, double peak) {
    if (t <= 0 || t >= 1) return 0;
    final half = (t * 2.0) % 1.0;
    return math.sin(half * math.pi) * peak;
  }

  double _singleWave(double t, double peak) {
    if (t <= 0 || t >= 1) return 0;
    return math.sin(t * math.pi) * peak;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 790.0, size.height / 648.0);
    final dx = (size.width - 790.0 * scale) / 2.0 - 65.0 * scale;
    final dy = (size.height - 648.0 * scale) / 2.0 - 120.0 * scale;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);

    final breath = reducedMotion ? 0.0 : _breathWave();
    final isAction = !reducedMotion && action > 0;
    final hop = isAction
        ? _hopTransform(action)
        : (dy: 0.0, sx: 1.0, sy: 1.0, deg: 0.0);

    final showHappyEye = isPetting || mood == CrowMood.happy;
    final showSleepEye = !showHappyEye && mood == CrowMood.sleepy;
    final showSparkles = !isPetting && mood == CrowMood.happy;
    final showZzz = !isPetting && mood == CrowMood.sleepy;
    final showHearts = isPetting;

    // 1. Ground shadow (shrinks slightly at hop apex).
    final shadowPeak = isAction ? _singleWave(action, 1.0) : 0.0;
    final shadowScaleX = 1.0 - 0.34 * shadowPeak;
    final shadowAlpha = 1.0 - 0.50 * shadowPeak;
    _withPivot(
      canvas,
      const Offset(450, 700),
      scaleX: shadowScaleX,
      draw: () {
        canvas.drawPath(
          _CrowPaths.ground,
          Paint()..color = _ground.withValues(alpha: shadowAlpha),
        );
      },
    );

    // 2. Sparkles (happy mood, not petting).
    if (showSparkles) {
      final glintPhase = reducedMotion ? 0.0 : (ambient * 6.0) % 1.0;
      final glint = reducedMotion
          ? 0.0
          : (1.0 - math.cos(glintPhase * 2.0 * math.pi)) * 0.5;
      final sparkleScale = 1.0 - 0.2 * glint;
      _withPivot(
        canvas,
        const Offset(750, 200),
        rotateDeg: 9.0 * glint,
        scaleX: sparkleScale,
        scaleY: sparkleScale,
        draw: () {
          final paint = Paint()..color = _sparkle;
          canvas.drawPath(_CrowPaths.sparkleLarge, paint);
          canvas.drawPath(_CrowPaths.sparkleSmall, paint);
        },
      );
    }

    // 3. Zzz (sleepy mood).
    if (showZzz) {
      final snore = reducedMotion ? 0.5 : breath;
      final opacity = reducedMotion ? 0.85 : (0.4 + 0.6 * snore);
      canvas.save();
      canvas.translate(
        reducedMotion ? 0 : 10.0 * snore,
        reducedMotion ? 0 : -34.0 * snore,
      );
      canvas.drawPath(
        _CrowPaths.zzz,
        Paint()
          ..color = _zzz.withValues(alpha: opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.restore();
    }

    // 4. Hearts (petting).
    if (showHearts) {
      final ht = reducedMotion ? 0.5 : action.clamp(0.0, 1.0);
      final double opacity;
      if (reducedMotion) {
        opacity = 1.0;
      } else if (ht < 0.25) {
        opacity = ht / 0.25;
      } else if (ht < 0.70) {
        opacity = 1.0;
      } else {
        opacity = (1.0 - (ht - 0.70) / 0.30).clamp(0.0, 1.0);
      }
      final moveP = reducedMotion ? 0.5 : Curves.easeOut.transform(ht);
      canvas.save();
      canvas.translate(-40 + 52 * moveP, 90 - 135 * moveP);
      canvas.drawPath(
        _CrowPaths.hearts,
        Paint()..color = _heart.withValues(alpha: opacity),
      );
      canvas.restore();
    }

    // 5. Seated crow jump group.
    final thinkingBounceDy =
        (!reducedMotion && mood == CrowMood.thinking && !isAction)
        ? -math.sin(((ambient * 10.0) % 1.0) * math.pi).abs() * 14.0
        : 0.0;

    _withPivot(
      canvas,
      const Offset(447, 697),
      translateY: hop.dy + thinkingBounceDy,
      rotateDeg: hop.deg,
      scaleX: hop.sx,
      scaleY: hop.sy,
      draw: () {
        // Tail.
        final tailDeg = isAction ? _singleWave(action, 13.0) : 0.0;
        _withPivot(
          canvas,
          const Offset(381, 643),
          rotateDeg: tailDeg,
          draw: () {
            canvas.drawPath(_CrowPaths.tail, Paint()..color = _ink);
          },
        );

        // Far leg.
        final farLegDeg = (!reducedMotion && mood == CrowMood.idle && !isAction)
            ? _farLegTapDeg()
            : 0.0;
        _withPivot(
          canvas,
          const Offset(617, 648),
          rotateDeg: farLegDeg,
          draw: () {
            canvas.drawPath(_CrowPaths.farLegFill, Paint()..color = _ink);
            canvas.drawPath(
              _CrowPaths.farLegStroke,
              Paint()
                ..color = _leg
                ..style = PaintingStyle.stroke
                ..strokeWidth = 18
                ..strokeCap = StrokeCap.round,
            );
          },
        );

        // Breathing bird group.
        final bodyScaleX = 1.0 + 0.006 * breath;
        final bodyScaleY = 1.0 - 0.021 * breath;
        _withPivot(
          canvas,
          const Offset(465, 697),
          scaleX: bodyScaleX,
          scaleY: bodyScaleY,
          draw: () {
            canvas.drawPath(_CrowPaths.body, Paint()..color = _ink);

            // Head transform based on mood / petting.
            double headDeg = 0;
            double headDy = 0;
            if (isPetting && !reducedMotion) {
              headDeg = -7.0;
            } else if (!reducedMotion) {
              switch (mood) {
                case CrowMood.idle:
                  headDeg = _curiousDeg();
                case CrowMood.thinking:
                  final p = (ambient * 6.0) % 1.0;
                  headDeg = -6.0 + math.sin(p * 2.0 * math.pi) * 4.5;
                case CrowMood.happy:
                  headDeg = -4.0 + breath * 3.0;
                case CrowMood.sleepy:
                  headDeg = 7.0 + 6.0 * breath;
                  headDy = 9.0 * breath;
              }
            } else if (mood == CrowMood.sleepy) {
              headDeg = 9.0;
              headDy = 4.0;
            } else if (mood == CrowMood.thinking) {
              headDeg = -6.0;
            }

            _withPivot(
              canvas,
              const Offset(498, 430),
              translateY: headDy,
              rotateDeg: headDeg,
              draw: () {
                canvas.drawPath(_CrowPaths.head, Paint()..color = _ink);

                // Crest.
                final crestDeg = isAction ? _singleWave(action, 13.0) : 0.0;
                _withPivot(
                  canvas,
                  const Offset(494, 244),
                  rotateDeg: crestDeg,
                  draw: () {
                    canvas.drawPath(_CrowPaths.crest, Paint()..color = _ink);
                  },
                );

                // Lower jaw + upper bill.
                final jawDeg = isPetting && isAction
                    ? _doubleWave(action, 15.0)
                    : 0.0;
                _withPivot(
                  canvas,
                  const Offset(616, 380),
                  rotateDeg: jawDeg,
                  draw: () {
                    canvas.drawPath(_CrowPaths.lowerJaw, Paint()..color = _jaw);
                  },
                );
                canvas.drawPath(_CrowPaths.upperBill, Paint()..color = _bill);

                // Eyes.
                if (showHappyEye) {
                  canvas.drawPath(
                    _CrowPaths.happyEye,
                    Paint()
                      ..color = Colors.white
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = 13
                      ..strokeCap = StrokeCap.round,
                  );
                } else if (showSleepEye) {
                  canvas.drawPath(
                    _CrowPaths.sleepEye,
                    Paint()
                      ..color = Colors.white
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = 12
                      ..strokeCap = StrokeCap.round,
                  );
                } else {
                  final eyeScaleY = reducedMotion ? 1.0 : _blinkScaleY();
                  _withPivot(
                    canvas,
                    const Offset(534, 317),
                    scaleY: eyeScaleY,
                    draw: () {
                      canvas.drawCircle(
                        const Offset(534, 317),
                        49,
                        Paint()..color = Colors.white,
                      );
                      canvas.drawCircle(
                        const Offset(534, 317),
                        37.5,
                        Paint()..color = _pupil,
                      );
                    },
                  );
                }
              },
            );

            // Wing.
            final wingDeg = isAction
                ? _doubleWave(action, isPetting ? 54.0 : 28.0)
                : (!reducedMotion && mood == CrowMood.thinking
                      ? math.sin(((ambient * 10.0) % 1.0) * 2.0 * math.pi) * 4.0
                      : 0.0);
            _withPivot(
              canvas,
              const Offset(416, 460),
              rotateDeg: wingDeg,
              draw: () {
                canvas.drawPath(_CrowPaths.wing, Paint()..color = _ink);
                canvas.drawPath(
                  _CrowPaths.wingStripe,
                  Paint()..color = Colors.white,
                );
              },
            );
          },
        );

        // Forward foot.
        final footDeg = isAction ? _singleWave(action, 33.0) : 0.0;
        _withPivot(
          canvas,
          const Offset(535, 678),
          rotateDeg: footDeg,
          draw: () {
            canvas.drawPath(
              _CrowPaths.foot,
              Paint()
                ..color = _leg
                ..style = PaintingStyle.stroke
                ..strokeWidth = 18
                ..strokeCap = StrokeCap.round,
            );
          },
        );
      },
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CrowMascotPainter oldDelegate) {
    return oldDelegate.mood != mood ||
        oldDelegate.ambient != ambient ||
        oldDelegate.action != action ||
        oldDelegate.isPetting != isPetting ||
        oldDelegate.reducedMotion != reducedMotion;
  }
}
