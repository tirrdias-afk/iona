import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../iona_math.dart';
import '../widgets/dot_character.dart';
import '../widgets/shiny_button.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.onDone, this.onGoogle});

  final VoidCallback onDone;

  /// Настоящий вход через Google. Возвращает текст ошибки или null при успехе.
  /// Если не задан — кнопка просто ведёт дальше (как раньше).
  final Future<String?> Function()? onGoogle;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  final Stopwatch _clock = Stopwatch();
  final BlinkState _blink = BlinkState();
  late final Ticker _ticker;
  Timer? _loginTimer;
  int? _busy;
  double _busyAt = -9;
  double _pokeAt = -1e9;
  double _pox = 0;
  double _poy = 0;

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
  }

  @override
  void dispose() {
    _loginTimer?.cancel();
    _ticker.dispose();
    _blink.dispose();
    super.dispose();
  }

  void _loginTap(int id) {
    if (_busy != null) return;
    setState(() {
      _busy = id;
      _busyAt = _sec;
    });
    final google = widget.onGoogle;
    if (id == 1 && google != null) {
      unawaited(_googleLogin(google));
      return;
    }
    _loginTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted && _busy == id) widget.onDone();
    });
  }

  Future<void> _googleLogin(Future<String?> Function() google) async {
    final error = await google();
    if (!mounted) return;
    if (error == null) {
      widget.onDone();
      return;
    }
    setState(() => _busy = null);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
    );
  }

  void _poke(Offset local) {
    if (_sec < 2) return;
    setState(() {
      _pokeAt = _now;
      _pox = local.dx - 130;
      _poy = local.dy - 130;
    });
  }

  (double, double) _btnIntro(
    double ti,
    double a,
    double b,
    double ph,
    double sec,
    double amp,
  ) {
    final e = eOut3(iv(ti, a, b));
    return (
      (1 - e) * 36 + 1.6 * math.sin(sec * 1.3 + ph) * amp,
      clampD(iv(ti, a, b) * 1.3),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final sec = _sec;
    final ti = sec / 2.2;
    final amp = eIO(iv(ti, .55, 1));

    final bme = _busy == null ? 0.0 : eIO(clampD((sec - _busyAt) / .45));

    final pu = clampD((now - _pokeAt) / 1000);
    final pk = pu > 0 && pu < 1;
    final sq = pk ? math.sin(pu * math.pi * 3) * math.exp(-3.5 * pu) : 0.0;
    final pb = pu > 0 && pu < .35 ? math.sin(math.pi * pu / .35) : 0.0;
    final b = math.max(_blink.value(now), math.max(pb, .12 * bme));

    final introS = .6 + .4 * eBack(iv(ti, 0, .55));
    final br = math.sin(sec * 1.7) * amp;

    final b1 = _btnIntro(ti, .55, .9, 0, sec, amp);
    final b2 = _btnIntro(ti, .65, 1, 1.7, sec, amp);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned.fill(
          child: CustomPaint(painter: _LoginBackgroundPainter()),
        ),
        Positioned(
          top: 104,
          left: 0,
          right: 0,
          child: Opacity(
            opacity: eOut(iv(ti, .3, .7)),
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
        Positioned(
          left: 70.5,
          top: 230.5,
          width: 260,
          height: 260,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _poke(d.localPosition),
            child: CustomPaint(
              painter: DotCharacterPainter(
                grid: gBig,
                cx: 130,
                cy: 130,
                sec: sec,
                reveal: iv(ti, .02, .7),
                fy: 4 * math.sin(sec * 1.1) * amp,
                ang:
                    2.2 * math.pi / 180 * math.sin(sec * 1.25) * amp -
                    14 * math.pi / 180 * (1 - eOut(iv(ti, 0, .7))),
                sx: introS * (1 - .003 * br) * (1 - .03 * sq),
                sy: introS * (1 + .012 * br) * (1 + .05 * sq),
                lx:
                    (3 * math.sin(sec * .8) + 1.5 * math.sin(sec * 1.7 + 1)) *
                    amp,
                ly: 2 * math.sin(sec * .55 + 2) * amp + 7 * bme,
                b: b,
                pu: pu,
                pox: _pox,
                poy: _poy,
              ),
            ),
          ),
        ),
        Positioned(
          left: 23,
          top: 540,
          width: 356,
          height: 73,
          child: Opacity(
            opacity: b1.$2,
            child: Transform.translate(
              offset: Offset(0, b1.$1),
              child: ShinyButton(
                width: 356,
                loadingWidth: 110,
                height: 73,
                radius: 37,
                background: Colors.white,
                foreground: Colors.black,
                shine: Colors.black.withValues(alpha: .07),
                shineDelay: 3,
                label: 'continue with google',
                loading: _busy == 1,
                dim: _busy != null && _busy != 1,
                locked: _busy != null,
                onTap: () => _loginTap(1),
              ),
            ),
          ),
        ),
        Positioned(
          left: 23,
          top: 628,
          width: 356,
          height: 73,
          child: Opacity(
            opacity: b2.$2,
            child: Transform.translate(
              offset: Offset(0, b2.$1),
              child: ShinyButton(
                width: 356,
                loadingWidth: 110,
                height: 73,
                radius: 37,
                background: const Color(0xFF727272),
                foreground: Colors.white,
                shine: Colors.white.withValues(alpha: .16),
                shineDelay: 4.2,
                label: 'continue with icloud',
                loading: _busy == 2,
                dim: _busy != null && _busy != 2,
                locked: _busy != null,
                onTap: () => _loginTap(2),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LoginBackgroundPainter extends CustomPainter {
  const _LoginBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);
    canvas.save();
    canvas.translate(size.width * .43, 0);
    canvas.scale(1, 114 / 490);
    canvas.drawCircle(
      Offset.zero,
      245,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          245,
          [
            const Color(0xFF2E2E2E),
            const Color(0xFF2E2E2E).withValues(alpha: 0),
          ],
          const [0, 1],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LoginBackgroundPainter oldDelegate) => false;
}
