import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

enum CrowMood {
  idle,
  thinking,
  happy,
  sleepy,
  looking,
  waving,
  perched,
  peeking,
}

enum CrowPose { sitting, standing }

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
    this.pose = CrowPose.sitting,
    this.togglePoseOnTap = false,
  });

  final double size;
  final CrowMood mood;
  final bool interactive;
  final CrowPose pose;
  final bool togglePoseOnTap;

  @override
  State<CrowMascot> createState() => _CrowMascotState();
}

enum _Act {
  rest(0),
  pet(850),
  jump(800),
  annoyed(1450),
  flap(820),
  walk(2400),
  peck(1550),
  preen(2200),
  stretch(1680),
  wobble(1050),
  shake(920),
  nap(4800),
  glance(1250),
  peek(2350),
  wave(1350);

  const _Act(this.ms);
  final int ms;
}

// Follow a moving target on the existing paint clock. Restarting a tween
// for each pointer event can stall it when input arrives faster than frames.
class _CrowGaze {
  Offset value = Offset.zero;
  Offset target = Offset.zero;
  Duration? _previous;

  void reset() {
    _previous = null;
    value = target = Offset.zero;
  }

  void advance(Duration now) {
    final previous = _previous;
    _previous = now;
    if (value == target || previous == null) return;
    final delta = target - value;
    final dt = (now - previous).inMicroseconds;
    value = delta.distanceSquared < 0.0001
        ? target
        : value + delta * (1 - math.exp(-dt / 48000));
  }
}

class _CrowMascotState extends State<CrowMascot>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  late final _action = AnimationController(vsync: this);
  late bool _standing = widget.pose == CrowPose.standing;
  late final _stance = AnimationController(
    vsync: this,
    value: _standing ? 1 : 0,
  );
  final _gaze = _CrowGaze();
  late final _motion = Listenable.merge([_ambient, _action, _stance]);

  final _random = math.Random();
  final _idleQueue = <_Act>[];
  _Act _act = _Act.rest;
  bool _disableAnimations = false;
  bool _inForeground =
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed ||
      WidgetsBinding.instance.lifecycleState == null;
  bool _visible = false;
  bool _holding = false;
  Offset? _touchStart;
  Timer? _idleTimer;
  Timer? _staticPetTimer;
  Timer? _tapWindow;
  int _taps = 0;

  bool get _awake => _inForeground && _visible && !_disableAnimations;
  bool get _playful => widget.togglePoseOnTap && widget.interactive;
  bool get _intermittent =>
      widget.mood == CrowMood.perched || widget.mood == CrowMood.peeking;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ambient.addListener(() {
      if (_playful) {
        _gaze.advance(_ambient.lastElapsedDuration ?? Duration.zero);
      }
    });
    _action.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_holding && mounted) {
        setState(() => _act = _Act.rest);
        _scheduleIdle();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wasVisible = _visible;
    _visible = TickerMode.valuesOf(context).enabled;
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _syncMotion();
    if (!wasVisible && _awake) {
      if (widget.mood == CrowMood.waving) _play(_Act.wave);
      if (widget.mood == CrowMood.happy) _play(_Act.jump);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (foreground == _inForeground) return;
    setState(() => _inForeground = foreground);
    _syncMotion();
    if (_awake && _playful) _play(_Act.stretch);
  }

  @override
  void didUpdateWidget(covariant CrowMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pose != widget.pose ||
        oldWidget.togglePoseOnTap != widget.togglePoseOnTap) {
      _standing = widget.pose == CrowPose.standing;
      _changePose();
    }
    if (oldWidget.mood != widget.mood) {
      _idleTimer?.cancel();
      _action.reset();
      _act = _Act.rest;
      _syncMotion();
      if (widget.mood == CrowMood.happy) _play(_Act.jump);
      if (widget.mood == CrowMood.waving) _play(_Act.wave);
    }
    if (oldWidget.togglePoseOnTap != widget.togglePoseOnTap ||
        oldWidget.interactive != widget.interactive) {
      _gaze.reset();
      _scheduleIdle();
    }
  }

  void _syncMotion() {
    if (!_awake) {
      _idleTimer?.cancel();
      _tapWindow?.cancel();
      _staticPetTimer?.cancel();
      _taps = 0;
      _holding = false;
      _touchStart = null;
      _act = _Act.rest;
      _ambient.stop();
      _action.reset();
      _gaze.reset();
      _stance.value = _standing ? 1 : 0;
      if (_disableAnimations) _ambient.reset();
    } else if (_intermittent) {
      _ambient.reset();
      if (!_action.isAnimating && _idleTimer?.isActive != true) _scheduleIdle();
    } else if (!_ambient.isAnimating) {
      _ambient.repeat();
      _scheduleIdle();
    }
  }

  void _scheduleIdle() {
    _idleTimer?.cancel();
    if (!_awake || _holding || _touchStart != null) return;
    if (_intermittent) {
      final peek = widget.mood == CrowMood.peeking;
      _idleTimer = Timer(
        Duration(
          seconds: peek ? 18 + _random.nextInt(19) : 4 + _random.nextInt(6),
        ),
        () => _play(peek ? _Act.peek : _Act.glance),
      );
      return;
    }
    if (!_playful) return;
    _idleTimer = Timer(Duration(seconds: 8 + _random.nextInt(13)), () {
      if (_idleQueue.isEmpty) {
        _idleQueue.addAll([
          _Act.walk,
          _Act.peck,
          _Act.preen,
          _Act.stretch,
          _Act.wobble,
          _Act.shake,
        ]);
        _idleQueue.shuffle(_random);
        _idleQueue.insert(0, _Act.nap);
      }
      _play(_idleQueue.removeLast());
    });
  }

  void _changePose() {
    final target = _standing ? 1.0 : 0.0;
    if (!_awake) {
      _stance.value = target;
      return;
    }
    _stance.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 196, damping: 28),
        _stance.value,
        target,
        _stance.velocity,
        snapToEnd: true,
      ),
    );
  }

  void _play(_Act act) {
    if (!_awake) return;
    _idleTimer?.cancel();
    setState(() => _act = act);
    _action.duration = Duration(milliseconds: act.ms);
    if (_holding) {
      _action.value = 0;
      _action.animateTo(0.5, duration: const Duration(milliseconds: 230));
    } else {
      _action.forward(from: 0);
    }
  }

  void _petCrow() {
    HapticFeedback.lightImpact();
    if (_playful && !_disableAnimations) {
      _tapWindow?.cancel();
      _tapWindow = Timer(const Duration(milliseconds: 350), () => _taps = 0);
      _taps++;
    }
    if (_playful && _taps <= 2) {
      setState(() => _standing = !_standing);
      _changePose();
    }
    if (_disableAnimations) {
      _showStaticPet();
    } else if (_taps >= 3) {
      if (_act != _Act.annoyed) _play(_Act.annoyed);
    } else {
      _play(_taps == 2 ? _Act.jump : _Act.pet);
    }
  }

  void _showStaticPet() {
    _staticPetTimer?.cancel();
    setState(() => _act = _Act.pet);
    _staticPetTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _act = _Act.rest);
    });
  }

  void _track(Offset? point) {
    if (!_awake) return;
    _gaze.target = point == null
        ? Offset.zero
        : Offset(
            (point.dx * 2 / widget.size - 1).clamp(-1.0, 1.0),
            (point.dy * 2 / widget.size - 0.8).clamp(-1.0, 1.0),
          );
  }

  void _release(Offset? end) {
    final start = _touchStart;
    _touchStart = null;
    _track(null);
    if (_holding) {
      _holding = false;
      if (_awake) _action.forward();
    } else if (end != null &&
        start != null &&
        start.dy - end.dy > widget.size * 0.27 &&
        (start.dx - end.dx).abs() < start.dy - end.dy) {
      _play(_Act.flap);
    } else if (_act == _Act.rest) {
      _scheduleIdle();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _idleTimer?.cancel();
    _tapWindow?.cancel();
    _staticPetTimer?.cancel();
    _stance.dispose();
    _ambient.dispose();
    _action.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget art = RepaintBoundary(
      child: CustomPaint(
        size: Size(widget.size, widget.size * 760 / 790),
        painter: _CrowMascotPainter(
          repaint: _motion,
          mood: widget.mood,
          stanceAnimation: _stance,
          ambientAnimation: _ambient,
          actionAnimation: _action,
          act: _act,
          gaze: _gaze,
          grounded: widget.togglePoseOnTap,
          reducedMotion: _disableAnimations,
        ),
      ),
    );
    if (!widget.interactive) return art;
    if (_playful) {
      // Observe movement without claiming vertical drags from the board form.
      art = MouseRegion(
        onHover: (event) => _track(event.localPosition),
        onExit: (_) => _track(null),
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            _idleTimer?.cancel();
            _touchStart = event.localPosition;
            _track(event.localPosition);
          },
          onPointerMove: (event) => _track(event.localPosition),
          onPointerUp: (event) => _release(event.localPosition),
          onPointerCancel: (_) => _release(null),
          child: art,
        ),
      );
    }
    return Semantics(
      button: true,
      label: 'Pet the crow',
      value: _playful ? (_standing ? 'standing' : 'sitting') : null,
      hint: _playful
          ? (_standing ? 'Make the crow sit' : 'Make the crow stand')
          : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _petCrow,
        onLongPressStart: !_playful
            ? null
            : (details) {
                if (_disableAnimations) {
                  _showStaticPet();
                  return;
                }
                _holding = true;
                _play(_Act.pet);
              },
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

    canvas.drawPath(
      _CrowPaths.markHead,
      Paint()..color = const Color(0xFF111216),
    );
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
  _CrowMascotPainter({
    required super.repaint,
    required this.mood,
    required this.stanceAnimation,
    required this.ambientAnimation,
    required this.actionAnimation,
    required this.act,
    required this.gaze,
    required this.grounded,
    required this.reducedMotion,
  });

  final CrowMood mood;
  final Animation<double> stanceAnimation;
  final Animation<double> ambientAnimation;
  final Animation<double> actionAnimation;
  final _Act act;
  final _CrowGaze gaze;
  bool get isPetting => act == _Act.pet;
  final bool grounded;
  final bool reducedMotion;

  // Temporary actions return to the pose selected by the user.
  double get stance {
    final base = stanceAnimation.value;
    return switch (act) {
      _Act.walk => base + (1 - base) * _hold(0.18, 0.82),
      _Act.nap || _Act.peck => base * (1 - _hold(0.17, 0.83)),
      _ => base,
    };
  }

  double get ambient => ambientAnimation.value;
  double get action => actionAnimation.value;

  static const Color _ground = Color(0xFFE9E8E4);
  static const Color _ink = Color(0xFF111216);
  static const Color _pupil = Color(0xFF010103);
  static const Color _leg = Color(0xFF404145);
  static const Color _jaw = Color(0xFF0C0D10);
  static const Color _bill = Color(0xFF2D2F36);
  static const Color _sparkle = Color(0xFFFFBB25);
  static const Color _zzz = Color(0xFF5E6678);
  static const Color _heart = Color(0xFFF17768);

  final _inkPaint = Paint()..color = _ink;
  final _whitePaint = Paint()..color = Colors.white;
  final _pupilPaint = Paint()..color = _pupil;
  final _jawPaint = Paint()..color = _jaw;
  final _billPaint = Paint()..color = _bill;
  final _shadowPaint = Paint();
  final _legPaint = Paint()..strokeCap = StrokeCap.round;

  late final _eyePaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  late final _snorePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 10
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  late final _sparklePaint = Paint()..color = _sparkle;
  late final _heartPaint = Paint();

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
    if (translateX == 0 &&
        translateY == 0 &&
        rotateDeg == 0 &&
        scaleX == 1 &&
        scaleY == 1) {
      draw();
      return;
    }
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

  // Smooth the ends of each movement so a held pose starts and stops at rest.
  double _ease(double t, double start, double end) {
    final x = ((t - start) / (end - start)).clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  double _hold(double enter, double leave) =>
      _ease(action, 0, enter) - _ease(action, leave, 1);

  // Each foot travels only during its own swing. Subtracting the body
  // displacement keeps the supporting foot anchored to the ground.
  double get _stride => ((action - 0.18) / 0.64).clamp(0.0, 1.0) * 4;

  Offset _step(bool far, double travel) {
    if (act != _Act.walk) return Offset.zero;
    final first = far ? 1.0 : 0.0;
    final out = _ease(_stride, first, first + 1);
    final back = _ease(_stride, first + 2, first + 3);
    return Offset(
      70 * (out - back) - travel,
      -42 * math.sin(math.pi * (out + back)).abs(),
    );
  }

  double _blinkScaleY() {
    if (act == _Act.glance || act == _Act.peek) {
      final half = act == _Act.peek ? 0.04 : 0.075;
      return 1 -
          0.94 *
              (_ease(action, 0.5 - half, 0.5) - _ease(action, 0.5, 0.5 + half));
    }
    final t = (ambient * 2) % 1;
    double blink(double start) =>
        _ease(t, start, start + 0.015) - _ease(t, start + 0.015, start + 0.03);
    return 1 - 0.93 * (blink(0.34) + blink(0.87) + blink(0.93));
  }

  double _curiousDeg() {
    final t = ambient;
    return -6 * (_ease(t, 0.34, 0.38) - _ease(t, 0.50, 0.54)) +
        4 * (_ease(t, 0.78, 0.82) - _ease(t, 0.89, 0.94));
  }

  double _farLegTapDeg() {
    final t = ambient;
    if (t <= 0.72 || t >= 0.86) return 0;
    return _doubleWave((t - 0.72) / 0.14, -14);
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
    return (1 - math.cos(t * 4 * math.pi)) * 0.5 * peak;
  }

  double _singleWave(double t, double peak) {
    if (t <= 0 || t >= 1) return 0;
    return (1 - math.cos(t * 2 * math.pi)) * 0.5 * peak;
  }

  // The toes roll forward while the ankles slide under the rising body.
  void _drawLeg(
    Canvas canvas, {
    required bool far,
    required double tap,
    required double travel,
  }) {
    final ankle =
        _step(far, travel) +
        Offset.lerp(
          far ? const Offset(658, 690) : const Offset(524, 697),
          far ? const Offset(558, 695) : const Offset(419, 695),
          stance,
        )!;
    final hip = Offset.lerp(
      far ? const Offset(588, 633) : const Offset(524, 692),
      far ? const Offset(548, 552) : const Offset(431, 573),
      stance,
    )!;
    final paint = _legPaint
      ..color = far ? _ink : _leg
      ..strokeWidth = 23;
    canvas.drawLine(hip, ankle, paint);
    _withPivot(
      canvas,
      ankle,
      rotateDeg: (far ? -69.0 : -80.0) * (1 - stance) + tap,
      draw: () {
        paint.strokeWidth = 18;
        canvas.drawLine(ankle, ankle + const Offset(71, 3), paint);
        canvas.drawLine(ankle, ankle + const Offset(53, -23), paint);
        if (stance > 0) {
          canvas.drawLine(
            ankle,
            ankle + Offset(-31 * stance, 5 * stance),
            paint,
          );
        }
      },
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (mood == CrowMood.peeking && act != _Act.peek) return;
    final scale = math.min(size.width / 790.0, size.height / 760.0);
    final dx = (size.width - 790.0 * scale) / 2.0 - 65.0 * scale;
    final dy = (size.height - 760.0 * scale) / 2.0 + 15.0 * scale;

    canvas.save();
    if (act == _Act.peek) {
      canvas.clipRect(Offset.zero & size);
      canvas.translate(0, size.height - 510 * scale * _hold(0.22, 0.78));
    }
    canvas.translate(dx, dy);
    canvas.scale(scale);

    final breath = reducedMotion ? 0.0 : _breathWave();
    final isAction = !reducedMotion && (isPetting || act == _Act.jump);
    final walking = act == _Act.walk;
    final travel = walking
        ? 70 * (_ease(_stride, 0, 2) - _ease(_stride, 2, 4))
        : 0.0;
    final bob = walking ? _singleWave(_stride % 1, 14) : 0.0;
    final peck = act == _Act.peck
        ? _doubleWave(((action - 0.17) / 0.66).clamp(0.0, 1.0), 1)
        : 0.0;
    final preen = act == _Act.preen ? _hold(0.28, 0.72) : 0.0;
    final grumpy = act == _Act.annoyed ? _hold(0.2, 0.78) : 0.0;
    final doze = act == _Act.nap ? _hold(0.2, 0.8) : 0.0;
    final stretch = act == _Act.stretch ? _hold(0.4, 0.62) : 0.0;
    final shake = act == _Act.shake
        ? _singleWave(action, 1) * math.sin(action * 10 * math.pi)
        : 0.0;
    final wobble = act == _Act.wobble
        ? _singleWave(action, 1) * math.sin(action * 4 * math.pi)
        : 0.0;
    final scanning = !reducedMotion && mood == CrowMood.looking
        ? _ease(ambient, 0, 0.025) - _ease(ambient, 0.055, 0.08)
        : 0.0;
    final turn = math.max(scanning, math.max(preen, grumpy));
    final look = gaze.value;
    canvas.translate(travel, 0);
    final shifting = 4 * stance * (1 - stance);
    final hop = isAction && (!grounded || act == _Act.jump)
        ? _hopTransform(action)
        : (dy: 0.0, sx: 1.0, sy: 1.0, deg: 0.0);

    final lift = 116 * stance + bob;
    final petSmile = !isPetting || reducedMotion
        ? 1.0
        : _ease(action, 0, 0.14) - _ease(action, 0.76, 1);
    final showHappyEye =
        (isPetting && petSmile > 0.76) ||
        mood == CrowMood.happy ||
        act == _Act.jump ||
        (act == _Act.wave && action < 0.8);
    final showSleepEye =
        !showHappyEye &&
        (mood == CrowMood.sleepy || doze > 0.55 || preen > 0.8);
    final showSparkles = !isPetting && mood == CrowMood.happy;
    final showZzz = !isPetting && (mood == CrowMood.sleepy || doze > 0.5);
    final showHearts = isPetting;

    // 1. Ground shadow (shrinks slightly at hop apex).
    final shadowPeak = -hop.dy / 104;
    final shadowScaleX = 1.0 - 0.34 * shadowPeak - 0.24 * stance;
    final shadowAlpha = 1.0 - 0.50 * shadowPeak;
    _withPivot(
      canvas,
      const Offset(450, 700),
      scaleX: shadowScaleX,
      draw: () {
        canvas.drawPath(
          _CrowPaths.ground,
          _shadowPaint
            ..color = shadowPeak == 0
                ? _ground
                : _ground.withValues(alpha: shadowAlpha),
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
        translateY: -lift,
        rotateDeg: 9.0 * glint,
        scaleX: sparkleScale,
        scaleY: sparkleScale,
        draw: () {
          final paint = _sparklePaint;
          canvas.drawPath(_CrowPaths.sparkleLarge, paint);
          canvas.drawPath(_CrowPaths.sparkleSmall, paint);
        },
      );
    }

    // 3. Zzz (sleepy mood).
    if (showZzz) {
      final snore = reducedMotion ? 0.5 : breath;
      final opacity = reducedMotion
          ? 0.85
          : (0.4 + 0.6 * snore) * (act == _Act.nap ? doze : 1.0);
      canvas.save();
      canvas.translate(
        reducedMotion ? 0 : 10.0 * snore,
        reducedMotion ? 0 : -34.0 * snore,
      );
      canvas.drawPath(
        _CrowPaths.zzz,
        _snorePaint..color = _zzz.withValues(alpha: opacity),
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
      canvas.translate(-40 + 52 * moveP, 130 - 135 * moveP - lift);
      canvas.drawPath(
        _CrowPaths.hearts,
        _heartPaint..color = _heart.withValues(alpha: opacity),
      );
      canvas.restore();
    }

    // Keep the feet planted through pose changes, lifting only during a hop.
    final thinkingBounceDy =
        (!reducedMotion && mood == CrowMood.thinking && !isAction)
        ? _singleWave((ambient * 10) % 1.0, -14)
        : 0.0;

    _withPivot(
      canvas,
      const Offset(447, 697),
      translateY: hop.dy + thinkingBounceDy,
      rotateDeg: hop.deg,
      scaleX: hop.sx,
      scaleY: hop.sy,
      draw: () {
        _drawLeg(
          canvas,
          far: true,
          travel: travel,
          tap: reducedMotion || act != _Act.rest
              ? 0
              : mood == CrowMood.thinking
              ? _doubleWave((ambient * 12) % 1, -22)
              : mood == CrowMood.idle
              ? _farLegTapDeg() * (1 - stance)
              : 0,
        );
        _withPivot(
          canvas,
          const Offset(381, 643),
          translateY: -lift,
          rotateDeg:
              16 * stance +
              9 * shake +
              10 * peck +
              (isAction ? _singleWave(action, 13.0) : 0),
          draw: () => canvas.drawPath(_CrowPaths.tail, _inkPaint),
        );

        // Breathing bird group.
        final bodyScaleX = 1.0 + 0.006 * breath;
        final bodyScaleY = 1.0 - 0.021 * breath;
        _withPivot(
          canvas,
          const Offset(465, 697),
          translateY: -lift,
          rotateDeg:
              3.5 * shifting +
              12 * peck +
              10 * wobble +
              3 * shake -
              4 * stretch,
          scaleX: bodyScaleX,
          scaleY: bodyScaleY,
          draw: () {
            canvas.drawPath(_CrowPaths.body, _inkPaint);

            void drawWing() {
              // Wing.
              final wingDeg = isAction
                  ? (grounded
                        ? _singleWave(action, 14)
                        : _doubleWave(action, isPetting ? 54.0 : 28.0))
                  : (!reducedMotion && mood == CrowMood.thinking
                        ? math.sin(((ambient * 10.0) % 1.0) * 2.0 * math.pi) *
                              4.0
                        : 0.0);
              _withPivot(
                canvas,
                const Offset(416, 460),
                rotateDeg:
                    wingDeg +
                    10 * shifting +
                    12 * preen +
                    8 * shake +
                    7 * wobble +
                    56 * stretch +
                    4 * bob / 14 +
                    switch (act) {
                      _Act.flap => _doubleWave(action, 74),
                      _Act.wave =>
                        _hold(0.18, 0.8) *
                            (85 + 18 * math.sin(action * 6 * math.pi)),
                      _ => 0.0,
                    },
                draw: () {
                  canvas.drawPath(_CrowPaths.wing, _inkPaint);
                  canvas.drawPath(_CrowPaths.wingStripe, _whitePaint);
                },
              );
            }

            if (act == _Act.preen) drawWing();

            // Head transform based on mood / petting.
            double headDeg = 0;
            double headDy = 0;
            if (!reducedMotion) {
              switch (mood) {
                case CrowMood.perched:
                case CrowMood.peeking:
                  headDeg = -12 * _hold(0.35, 0.64);
                case CrowMood.waving:
                case CrowMood.looking:
                case CrowMood.idle:
                  headDeg = _curiousDeg() * (1 - peck);
                case CrowMood.thinking:
                  final p = (ambient * 6.0) % 1.0;
                  headDeg = -12.0 + math.sin(p * 2.0 * math.pi) * 4.5;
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
              translateX: look.dx * 19,
              translateY:
                  headDy + 14 * peck + 19 * doze - 26 * stretch + 7 * look.dy,
              rotateDeg:
                  headDeg -
                  (isPetting ? _singleWave(action, 7) : 0) +
                  13 * look.dy -
                  6 * look.dx +
                  65 * peck -
                  preen * (34 + 9 * math.sin(action * math.pi * 12)) +
                  13 * grumpy +
                  13 * doze -
                  14 * stretch -
                  5 * wobble +
                  6 * shake +
                  bob * 0.32,
              draw: () {
                canvas.drawPath(_CrowPaths.head, _inkPaint);

                // Crest.
                final crestDeg = isAction ? _singleWave(action, 13.0) : 0.0;
                _withPivot(
                  canvas,
                  const Offset(494, 244),
                  rotateDeg: crestDeg,
                  draw: () {
                    canvas.drawPath(_CrowPaths.crest, _inkPaint);
                  },
                );

                // Turn the bill across the head without collapsing the skull.
                if (turn > 0) {
                  canvas.save();
                  canvas.translate(498, 0);
                  canvas.scale(1 - 2 * turn, 1);
                  canvas.translate(-498, 0);
                }
                // Lower jaw + upper bill.
                final jawDeg = isPetting && isAction
                    ? _doubleWave(action, 15.0)
                    : 0.0;
                _withPivot(
                  canvas,
                  const Offset(616, 380),
                  rotateDeg: jawDeg,
                  draw: () {
                    canvas.drawPath(_CrowPaths.lowerJaw, _jawPaint);
                  },
                );
                canvas.drawPath(_CrowPaths.upperBill, _billPaint);
                if (turn > 0) canvas.restore();
                final eyeShift = -85 * turn + 13 * look.dx;
                if (eyeShift != 0) {
                  canvas.save();
                  canvas.translate(eyeShift, 0);
                }

                // Eyes.
                if (showHappyEye || showSleepEye) {
                  canvas.drawPath(
                    showHappyEye ? _CrowPaths.happyEye : _CrowPaths.sleepEye,
                    _eyePaint..strokeWidth = showHappyEye ? 13 : 12,
                  );
                } else {
                  final eyeScaleY = reducedMotion
                      ? 1.0
                      : _blinkScaleY() *
                            (isPetting ? 1 - petSmile : 1) *
                            (1 - 0.68 * grumpy);
                  _withPivot(
                    canvas,
                    const Offset(534, 317),
                    scaleY: eyeScaleY,
                    draw: () {
                      canvas.drawCircle(
                        const Offset(534, 317),
                        49,
                        _whitePaint,
                      );
                      canvas.drawCircle(
                        const Offset(534, 317) + look * 8,
                        37.5,
                        _pupilPaint,
                      );
                    },
                  );
                }
                if (eyeShift != 0) canvas.restore();
              },
            );

            if (act != _Act.preen) drawWing();
          },
        );
        _drawLeg(
          canvas,
          far: false,
          travel: travel,
          tap: isAction && !grounded ? _singleWave(action, 25) : 0,
        );
      },
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CrowMascotPainter oldDelegate) {
    return oldDelegate.mood != mood ||
        oldDelegate.stanceAnimation != stanceAnimation ||
        oldDelegate.ambientAnimation != ambientAnimation ||
        oldDelegate.actionAnimation != actionAnimation ||
        oldDelegate.grounded != grounded ||
        oldDelegate.act != act ||
        oldDelegate.gaze != gaze ||
        oldDelegate.reducedMotion != reducedMotion;
  }
}
