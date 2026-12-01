import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../iona_math.dart';

class RadarDevice {
  const RadarDevice(this.x, this.y, this.at);
  final double x;
  final double y;
  final double at;
}

/// Радар в панели подключения устройства.
class RadarPainter extends CustomPainter {
  RadarPainter({
    required this.sec,
    required this.reveal,
    required this.mode,
    required this.sel,
    required this.selU,
    required this.devices,
  });

  final double sec;
  final double reveal;
  final int mode;
  final int sel;
  final double selU;
  final List<RadarDevice> devices;

  static const rc = Offset(163.5, 175);

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..shader = ui.Gradient.radial(
        rc,
        175,
        [
          Colors.white.withValues(alpha: .086),
          Colors.white.withValues(alpha: 0),
        ],
        const [0, 1],
      );
    canvas.drawCircle(rc, 175, bg);

    for (var k = 0; k < 6; k++) {
      final r = 22 + 24.0 * k;
      final n = (2 * math.pi * r / 10.5).round();
      final rv = clampD(reveal * 3.4 - k * .4);
      if (rv <= 0) continue;

      final drift = sec * .05 * (k % 2 == 0 ? 1 : -1);
      var boost = 0.0;
      for (var w = 0; w < 2; w++) {
        final f = ((sec * .5 + w * .5) % 1) * 160;
        boost += math.exp(-math.pow(r - f, 2).toDouble() / 200) * (1 - f / 175);
      }

      for (var i = 0; i < n; i++) {
        final phi = i * 2 * math.pi / n + k * .35 + drift;
        final x = rc.dx + r * math.cos(phi);
        final y = rc.dy + r * math.sin(phi);
        final delta =
            (((sec * 1.25 - phi) % (2 * math.pi)) + 2 * math.pi) %
            (2 * math.pi);
        final tail = math.exp(-delta * 1.7);
        final a = clampD(.14 + .012 * k + .78 * tail + .5 * boost) * rv;
        final rad = (1.5 + 1.5 * tail + boost) * (.4 + .6 * rv);
        canvas.drawCircle(
          Offset(x, y),
          rad,
          Paint()..color = Colors.white.withValues(alpha: a),
        );
      }
    }

    for (final d in devices) {
      final age = sec - d.at;
      if (age > 0 && age < .9) {
        final u = age / .9;
        canvas.drawCircle(
          Offset(d.x, d.y),
          8 + 36 * eOut(u),
          Paint()
            ..color = Colors.white.withValues(alpha: (1 - u) * .55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }
    }

    if (sel >= 0 && mode > 0 && sel < devices.length) {
      final d = devices[sel];
      final vx = d.x - rc.dx;
      final vy = d.y - rc.dy;
      final n = (math.sqrt(vx * vx + vy * vy) / 9).floor();
      for (var j = 1; j < n; j++) {
        final u = j / n;
        double a;
        double r;
        if (mode == 1) {
          a = .35;
          r = 1.3;
        } else if (mode == 2) {
          final wv = .5 + .5 * math.sin(u * 7 - sec * 6);
          a = .2 + .8 * wv * wv * wv;
          r = 1.2 + 1.1 * wv;
        } else {
          a = .95;
          r = 2 + .4 * math.sin(u * 7 - sec * 5);
        }
        canvas.drawCircle(
          Offset(rc.dx + vx * u, rc.dy + vy * u),
          r,
          Paint()..color = Colors.white.withValues(alpha: a * selU),
        );
      }
      for (var i = 0; i < 12; i++) {
        final an = i * 2 * math.pi / 12 + sec * 1.6;
        canvas.drawCircle(
          Offset(d.x + math.cos(an) * 34, d.y + math.sin(an) * 34),
          1.7,
          Paint()..color = Colors.white.withValues(alpha: .95 * selU),
        );
      }
    }

    final pulse = (sec * .9) % 1;
    canvas.drawCircle(
      rc,
      6 + 12 * pulse,
      Paint()
        ..color = Colors.white.withValues(alpha: (1 - pulse) * .5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(rc, 3.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant RadarPainter oldDelegate) => true;
}
