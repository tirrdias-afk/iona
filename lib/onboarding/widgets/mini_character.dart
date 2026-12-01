import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../iona_math.dart';

class MiniTint {
  const MiniTint(this.core, this.edge, this.glow);
  final Color core;
  final Color edge;
  final Color glow;
}

const miniTints = <MiniTint>[
  MiniTint(Color(0xFF2084B6), Color(0xFF3298CB), Color(0xFF0498B0)),
  MiniTint(Color(0xFF8F0E9B), Color(0xFFA91BBA), Color(0xFF781084)),
  MiniTint(Color(0xFF55950D), Color(0xFF65AA16), Color(0xFF4C8410)),
];

class MiniPose {
  const MiniPose(this.x, this.y, this.t, this.w, this.e1, this.e2);
  final double x;
  final double y;
  final double t;
  final double w;
  final List<double> e1;
  final List<double> e2;
}

class MiniDrawData {
  const MiniDrawData({
    required this.index,
    required this.x,
    required this.y,
    required this.w,
    required this.opacity,
    required this.dy,
    required this.sx,
    required this.sy,
    required this.lx,
    required this.ly,
    required this.blink,
    required this.widen,
    required this.tint,
    required this.glow,
    required this.e1,
    required this.e2,
  });

  final int index;
  final double x;
  final double y;
  final double w;
  final double opacity;
  final double dy;
  final double sx;
  final double sy;
  final double lx;
  final double ly;
  final double blink;
  final double widen;
  final double tint;
  final double glow;
  final List<double> e1;
  final List<double> e2;
}

/// Три маленьких помощника на общем холсте 402×200.
class MiniCharactersPainter extends CustomPainter {
  MiniCharactersPainter(this.items);

  final List<MiniDrawData> items;

  @override
  void paint(Canvas canvas, Size size) {
    for (final o in items) {
      _draw(canvas, o);
    }
  }

  void _draw(Canvas canvas, MiniDrawData o) {
    final tint = miniTints[o.index];
    final hw = o.w / 2;

    canvas.save();
    canvas.translate(o.x, o.y - 380 + 32.5 + o.dy);
    canvas.scale(o.sx, o.sy);
    canvas.translate(0, -32.5);

    final path = Path();
    for (var k = 0; k <= 120; k++) {
      final a = 2 * math.pi * k / 120;
      final co = math.cos(a);
      final si = math.sin(a);
      final x = hw * co.sign * math.sqrt(co.abs());
      final y = 32.5 * si.sign * math.sqrt(si.abs());
      if (k == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    if (o.glow > .01) {
      canvas.drawPath(
        path,
        Paint()
          ..color = tint.glow.withValues(
            alpha: clampD(.63 * o.glow) * o.opacity,
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
    }

    final core = Color.lerp(const Color(0xFF252525), tint.core, o.tint)!;
    final edge = Color.lerp(const Color(0xFF444444), tint.edge, o.tint)!;
    final colors = <Color>[
      for (var j = 0; j < kStops.length; j++)
        mixColor(core, edge, kProf[j]).withValues(alpha: o.opacity),
    ];
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(0, 9.75),
          35.75,
          colors,
          kStops,
        ),
    );

    final eyePaint = Paint()
      ..color = const Color(0xFFD9D9D9).withValues(alpha: o.opacity)
      ..isAntiAlias = true;
    for (final eye in [o.e1, o.e2]) {
      final ww = eye[2] * (1 + .12 * o.widen);
      final hh = eye[3] * (1 - .92 * o.blink) * (1 + .18 * o.widen);
      final rect = Rect.fromLTWH(
        eye[0] + o.lx - ww / 2,
        eye[1] + o.ly - hh / 2,
        ww,
        hh,
      );
      final r = math.min(ww, hh) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(r)),
        eyePaint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant MiniCharactersPainter oldDelegate) => true;
}
