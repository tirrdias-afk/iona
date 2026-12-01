import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../iona_math.dart';

final gBig = makeGrid(100.5, 6);
final gMini = makeGrid(58.5, 3.52);
final gDev = makeGrid(25, 3.1);

/// Персонаж, собранный из точек. Глаза — «дырки» в сетке.
class DotCharacterPainter extends CustomPainter {
  DotCharacterPainter({
    required this.grid,
    required this.cx,
    required this.cy,
    required this.sec,
    this.reveal = 1,
    this.shim = .13,
    this.dotR = 1.5,
    this.fy = 0,
    this.ang = 0,
    this.sx = 1,
    this.sy = 1,
    this.lx = 0,
    this.ly = 0,
    this.b = 0,
    this.pu = 0,
    this.pox = 0,
    this.poy = 0,
  });

  final DotGrid grid;
  final double cx;
  final double cy;
  final double sec;
  final double reveal;
  final double shim;
  final double dotR;
  final double fy;
  final double ang;
  final double sx;
  final double sy;
  final double lx;
  final double ly;
  final double b;
  final double pu;
  final double pox;
  final double poy;

  @override
  void paint(Canvas canvas, Size size) {
    final u = grid.half / 100.5;
    canvas.save();
    canvas.translate(cx, cy + fy);
    canvas.rotate(ang);
    canvas.scale(sx, sy);

    final lxL = lx * u;
    final lyL = ly * u;
    final a = 14 * u;
    final bEye = math.max(2.5 * u, 38 * u * (1 - .93 * b));
    final e1 = -35.2 * u + lxL;
    final e2 = 34.8 * u + lxL;
    final ey = -3.2 * u + lyL;

    final rip = pu > 0 && pu < 1;
    final front = pu * 300 * u;
    final s2 = 512 * u * u;
    final paint = Paint()
      ..color = Colors.white
      ..isAntiAlias = true;

    for (var i = 0; i < grid.xs.length; i++) {
      final x = grid.xs[i];
      final y = grid.ys[i];
      final d = grid.ds[i];
      final sd = math.min(
        pillSd(x - e1, y - ey, a, bEye),
        pillSd(x - e2, y - ey, a, bEye),
      );
      final fe = clampD((sd - u) / (2.4 * u));
      if (fe <= 0) continue;

      final v = clampD(reveal * 1.9 - d / (140 * u) * .9);
      if (v <= 0) continue;

      var r =
          dotR * fe * eOut(v) * (1 + shim * math.sin(d * .045 / u - sec * 2.2));
      if (rip) {
        final dd = math.sqrt(
          math.pow(x - pox * u, 2).toDouble() +
              math.pow(y - poy * u, 2).toDouble(),
        );
        r *=
            1 +
            .9 * math.exp(-math.pow(dd - front, 2).toDouble() / s2) * (1 - pu);
      }
      if (r <= 0) continue;
      canvas.drawCircle(Offset(x, y), r, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DotCharacterPainter oldDelegate) => true;
}
