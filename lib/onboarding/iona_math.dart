import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Кадр, с которого снят макет. Все координаты в коде — в этих пикселях,
/// а наружу всё масштабируется через [DesignStage].
const double kIonaW = 402;
const double kIonaH = 874;

const int kBlinkMs = 360;

double clampD(double x, [double a = 0, double b = 1]) =>
    math.min(b, math.max(a, x));

double iv(double u, double a, double b) => clampD((u - a) / (b - a));

double eIO(double x) => x < .5 ? 2 * x * x : 1 - 2 * (1 - x) * (1 - x);

double eIOc(double x) =>
    x < .5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3).toDouble() / 2;

double eOut(double x) => 1 - (1 - x) * (1 - x);

double eOut3(double x) => 1 - math.pow(1 - x, 3).toDouble();

double eBack(double x) {
  const c1 = 1.70158;
  const c3 = c1 + 1;
  return 1 +
      c3 * math.pow(x - 1, 3).toDouble() +
      c1 * math.pow(x - 1, 2).toDouble();
}

double eIOBack(double x) {
  const c1 = 1.70158;
  const c2 = c1 * 1.525;
  return x < .5
      ? (math.pow(2 * x, 2).toDouble() * ((c2 + 1) * 2 * x - c2)) / 2
      : (math.pow(2 * x - 2, 2).toDouble() * ((c2 + 1) * (x * 2 - 2) + c2) +
                2) /
            2;
}

/// Моргание: 0 — глаз открыт, 1 — закрыт. [nowMs] и [startMs] в мс.
double blinkAt(double nowMs, double startMs, double a, double b) {
  final u = (nowMs - startMs) / (2 * kBlinkMs);
  if (u < 0 || u > 1) return 0;
  final tri = u < .5 ? u * 2 : (1 - u) * 2;
  return eIOc(iv(tri, a, b));
}

Color mixColor(Color a, Color b, double p) => Color.fromARGB(
  ((a.a + (b.a - a.a) * p) * 255).round().clamp(0, 255),
  ((a.r + (b.r - a.r) * p) * 255).round().clamp(0, 255),
  ((a.g + (b.g - a.g) * p) * 255).round().clamp(0, 255),
  ((a.b + (b.b - a.b) * p) * 255).round().clamp(0, 255),
);

const kStops = <double>[0, .218, .355, .482, .618, .755, .909, 1];
const kProf = <double>[0, .145, .23, .40, .645, .87, 1, 1];

/// Планировщик моргания, повторяющий тайминги из веб-версии.
class BlinkState {
  BlinkState({math.Random? random}) : _rnd = random ?? math.Random();

  final math.Random _rnd;
  double at = -1e9;

  Timer? _timer;
  Timer? _doubleTimer;
  double Function()? _now;
  bool _disposed = false;

  void start(double Function() nowMs) {
    _now = nowMs;
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(
      Duration(milliseconds: (2920 + _rnd.nextDouble() * 3200).round()),
      () {
        if (_disposed) return;
        at = _now!();
        if (_rnd.nextDouble() < .25) {
          _doubleTimer?.cancel();
          _doubleTimer = Timer(const Duration(milliseconds: 860), () {
            if (!_disposed) at = _now!();
          });
        }
        _schedule();
      },
    );
  }

  double value(double nowMs, [double a = 0, double b = 1]) =>
      blinkAt(nowMs, at, a, b);

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _doubleTimer?.cancel();
  }
}

class DotGrid {
  const DotGrid({
    required this.half,
    required this.pitch,
    required this.xs,
    required this.ys,
    required this.ds,
  });

  final double half;
  final double pitch;
  final List<double> xs;
  final List<double> ys;
  final List<double> ds;
}

DotGrid makeGrid(double half, double pitch, [double ang = 10.5]) {
  final xs = <double>[];
  final ys = <double>[];
  final ds = <double>[];
  final a = ang * math.pi / 180;
  final ca = math.cos(a);
  final sa = math.sin(a);
  final n = (half * 1.25 / pitch).ceil() + 1;

  for (var i = -n; i <= n; i++) {
    for (var j = -n; j <= n; j++) {
      final px = i * pitch + pitch * .283;
      final py = j * pitch + pitch * .383;
      final x = px * ca - py * sa;
      final y = px * sa + py * ca;
      final k =
          math.pow(x.abs() / half, 4).toDouble() +
          math.pow(y.abs() / half, 4).toDouble();
      if (k <= .985) {
        xs.add(x);
        ys.add(y);
        ds.add(math.sqrt(x * x + y * y));
      }
    }
  }
  return DotGrid(half: half, pitch: pitch, xs: xs, ys: ys, ds: ds);
}

double pillSd(double dx, double dy, double a, double b) {
  dx = dx.abs();
  dy = dy.abs();
  if (b >= a) {
    final k = math.max(0.0, dy - (b - a));
    return math.sqrt(dx * dx + k * k) - a;
  }
  return (math.sqrt((dx / a) * (dx / a) + (dy / b) * (dy / b)) - 1) * b;
}

/// Кусочная линейная функция для тряски кнопок.
double piecewise(double t, List<double> times, List<double> values) {
  if (t <= times.first) return values.first;
  if (t >= times.last) return values.last;
  for (var i = 1; i < times.length; i++) {
    if (t <= times[i]) {
      final u = (t - times[i - 1]) / (times[i] - times[i - 1]);
      return values[i - 1] + (values[i] - values[i - 1]) * u;
    }
  }
  return values.last;
}
