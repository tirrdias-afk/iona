import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../iona_math.dart';
import '../widgets/start_character.dart';

class StartPage extends StatefulWidget {
  const StartPage({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<StartPage> createState() => _StartPageState();
}

class _StartPageState extends State<StartPage>
    with SingleTickerProviderStateMixin {
  final Stopwatch _clock = Stopwatch();
  final BlinkState _blink = BlinkState();
  late final Ticker _ticker;
  Timer? _auto;
  double _squashAt = -1e9;

  double get _now => _clock.elapsedMilliseconds.toDouble();
  double get _sec => _now / 1000;

  @override
  void initState() {
    super.initState();
    _clock.start();
    _blink.start(() => _now);
    _ticker = createTicker((_) {
      if (mounted) setState(() {});
    })..start();
    _auto = Timer(const Duration(seconds: 7), widget.onDone);
  }

  @override
  void dispose() {
    _auto?.cancel();
    _ticker.dispose();
    _blink.dispose();
    super.dispose();
  }

  void _tap() {
    final now = _now;
    if (now - 1700 > 0 && now - _squashAt > 2000) {
      setState(() => _squashAt = now);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final sec = _sec;
    final ti = sec / 1.7;
    final t = (now % 5000) / 5000 * 2 * math.pi;

    final amp = eIO(iv(ti, .6, 1));
    final mod = 1 + .2 * math.sin(sec * .43);
    final sway = math.sin(t) * amp * mod;

    final lookX =
        (2.5 * math.sin(t - .5) * mod +
            2.2 * math.sin(sec * .83) +
            1.2 * math.sin(sec * 1.9 + 1)) *
        amp;
    final lookY = 1.6 * math.sin(sec * .61 + 2) * amp;

    final us = clampD((now - _squashAt) / 2000);
    final s = eIO(math.sin(math.pi * us));

    final bG = math.sin(sec * 1.9) * amp;
    final bP = math.sin(sec * 1.9 + 1.3) * amp;
    final bB = math.sin(sec * 1.9 + 2.4) * amp;

    final gS = 1 + .012 * bG;
    final pS = 1 + .010 * bP;
    final bS = 1 + .008 * bB + .035 * s;
    final pLift = -(gS - 1) * 202;
    final bLift = pLift - (pS - 1) * 202;

    double drop(double a, double b) => -(1 - eBack(iv(ti, a, b))) * 110;
    double fade(double a, double b) => eOut(iv(ti, a, b - .2));

    Widget character({
      required double size,
      required Color edge,
      required Color core,
      required double x,
      required double y,
      required double dx,
      required double dy,
      required double angle,
      required double scaleY,
      required double opacity,
      required double blink,
      required double eyeLookY,
      required double widen,
      bool sleepy = false,
      bool shadow = false,
      double pivotX = .5,
      double pivotY = .5,
      double eyeDx = 30,
      double eyeDy = -32,
      double eyeW = 40,
      double eyeH = 62,
      double eyeR = 10,
    }) {
      return Positioned(
        left: x + dx - size / 2,
        top: y + dy - size / 2,
        width: size,
        height: size,
        child: Opacity(
          opacity: opacity,
          child: CustomPaint(
            painter: StartCharacterPainter(
              size: size,
              edge: edge,
              core: core,
              pivotX: pivotX,
              pivotY: pivotY,
              angle: angle,
              scaleY: scaleY,
              blink: blink,
              lookX: lookX,
              lookY: eyeLookY,
              widen: widen,
              sleepy: sleepy,
              shadow: shadow,
              eyeDx: eyeDx,
              eyeDy: eyeDy,
              eyeW: eyeW,
              eyeH: eyeH,
              eyeR: eyeR,
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _StartBackgroundPainter()),
          ),
          Positioned(
            top: 104,
            left: 0,
            right: 0,
            child: Opacity(
              opacity: eOut(iv(ti, .5, 1)),
              child: const Text(
                'IONA',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
          character(
            size: 202,
            edge: const Color(0xFF80CB27),
            core: const Color(0xFF407903),
            x: 201,
            y: 630,
            dx: -.8 * s,
            dy: drop(0, .55),
            angle: .3 * math.pi / 180 * math.sin(t + 1.2) * amp,
            scaleY: gS,
            opacity: fade(0, .55),
            blink: _blink.value(now, .25, 1),
            eyeLookY: bG,
            widen: 0,
            sleepy: true,
          ),
          character(
            size: 202,
            edge: const Color(0xFFB823CB),
            core: const Color(0xFF750380),
            x: 201,
            y: 446,
            dx: 1.5 * math.sin(t + .6) * amp - 1.5 * s,
            dy: drop(.15, .7) + pLift,
            angle:
                .6 * math.pi / 180 * math.sin(t + .6) * amp -
                .7 * math.pi / 180 * s,
            scaleY: pS,
            opacity: fade(.15, .7),
            blink: _blink.value(now, .12, 1),
            eyeLookY: lookY,
            widen: 0,
            shadow: true,
          ),
          character(
            size: 190,
            edge: const Color(0xFF2A9FDA),
            core: const Color(0xFF065278),
            x: 201,
            y: 265,
            dx: 3 * sway + 4 * s,
            dy: drop(.3, .85) + bLift,
            angle:
                10 * math.pi / 180 * amp +
                3 * math.pi / 180 * sway +
                5 * math.pi / 180 * s,
            scaleY: bS,
            opacity: fade(.3, .85),
            blink: _blink.value(now, 0, .85),
            eyeLookY: lookY,
            widen: s,
            shadow: true,
            pivotX: .35,
            pivotY: .9,
            eyeDx: 28,
            eyeDy: 3,
            eyeW: 18,
            eyeH: 52,
            eyeR: 9,
          ),
        ],
      ),
    );
  }
}

class _StartBackgroundPainter extends CustomPainter {
  const _StartBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(201, 769),
          150,
          [
            const Color(0xFF252525),
            const Color(0xFF252525).withValues(alpha: .4),
            const Color(0xFF252525).withValues(alpha: 0),
          ],
          const [0, .45, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _StartBackgroundPainter oldDelegate) => false;
}
