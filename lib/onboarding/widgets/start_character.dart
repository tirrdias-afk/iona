import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../iona_math.dart';

/// Крупный «желейный» персонаж стартового экрана: суперэллипс,
/// радиальный градиент и глаза-пилюли (или сонные дуги).
class StartCharacterPainter extends CustomPainter {
  StartCharacterPainter({
    required this.size,
    required this.edge,
    required this.core,
    this.pivotX = .5,
    this.pivotY = .5,
    this.angle = 0,
    this.scaleY = 1,
    this.blink = 0,
    this.lookX = 0,
    this.lookY = 0,
    this.widen = 0,
    this.sleepy = false,
    this.shadow = false,
    this.eyeDx = 30,
    this.eyeDy = -32,
    this.eyeW = 40,
    this.eyeH = 62,
    this.eyeR = 10,
  });

  final double size;
  final Color edge;
  final Color core;
  final double pivotX;
  final double pivotY;
  final double angle;
  final double scaleY;
  final double blink;
  final double lookX;
  final double lookY;
  final double widen;
  final bool sleepy;
  final bool shadow;
  final double eyeDx;
  final double eyeDy;
  final double eyeW;
  final double eyeH;
  final double eyeR;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    canvas.save();

    // transform-origin: 50% 100% Сѓ РІРЅРµС€РЅРµР№ РѕР±С‘СЂС‚РєРё
    canvas.translate(size / 2, size);
    canvas.scale(1, scaleY);
    canvas.translate(-size / 2, -size);

    // transform-origin: pivot Сѓ РїРѕРІРѕСЂР°С‡РёРІР°РµРјРѕР№ РѕР±С‘СЂС‚РєРё
    canvas.translate(pivotX * size, pivotY * size);
    canvas.rotate(angle);
    canvas.translate(-pivotX * size, -pivotY * size);

    final path = _squirclePath(size);

    if (shadow) {
      canvas.drawPath(
        path.shift(Offset(0, size * .04)),
        Paint()
          ..color = Colors.black.withValues(alpha: .38)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }

    final colors = <Color>[
      for (var i = 0; i < kStops.length; i++) mixColor(core, edge, kProf[i]),
    ];
    final shader = ui.Gradient.radial(
      Offset(size / 2, size * .65),
      size * .55,
      colors,
      kStops,
    );
    canvas.drawPath(path, Paint()..shader = shader);

    if (sleepy) {
      _sleepyEye(canvas, size, -37, -7, lookX * .5, lookY);
      _sleepyEye(canvas, size, 37, -7, lookX * .5, lookY);
    } else {
      _pillEye(
        canvas,
        size,
        -eyeDx,
        eyeDy,
        eyeW,
        eyeH,
        eyeR,
        lookX,
        lookY,
        widen,
      );
      _pillEye(
        canvas,
        size,
        eyeDx,
        eyeDy,
        eyeW,
        eyeH,
        eyeR,
        lookX,
        lookY,
        widen,
      );
    }

    canvas.restore();
  }

  void _sleepyEye(
    Canvas canvas,
    double size,
    double dx,
    double dy,
    double lookX,
    double lookY,
  ) {
    canvas.save();
    canvas.translate(size / 2 + dx + lookX, size / 2 + dy + lookY);
    canvas.scale(1, 1 - .7 * blink);
    final path = Path()
      ..moveTo(4 - 21, 12 - 8)
      ..quadraticBezierTo(21 - 21, -9.6 - 8, 38 - 21, 10 - 8);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFDDDDDD)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  void _pillEye(
    Canvas canvas,
    double size,
    double dx,
    double dy,
    double w,
    double h,
    double radius,
    double lookX,
    double lookY,
    double widen,
  ) {
    canvas.save();
    canvas.translate(size / 2 + dx + lookX, size / 2 + dy + lookY);
    canvas.scale(1 + .12 * widen, (1 - .92 * blink) * (1 + .18 * widen));
    final rect = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(math.min(w, h) / 2)),
      Paint()
        ..color = const Color(0xFFDDDDDD)
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  Path _squirclePath(double size) {
    final path = Path();
    for (var i = 0; i <= 160; i++) {
      final a = 2 * math.pi * i / 160;
      final co = math.cos(a);
      final si = math.sin(a);
      final x = size / 2 * (1 + co.sign * math.sqrt(co.abs()));
      final y = size / 2 * (1 + si.sign * math.sqrt(si.abs()));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant StartCharacterPainter oldDelegate) => true;
}
