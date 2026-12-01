import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../iona_math.dart';
import '../widgets/dot_character.dart';
import '../widgets/radar_painter.dart';
import '../widgets/shiny_button.dart';

class _Device {
  _Device(this.name, this.r, this.deg, this.at);

  final String name;
  final double r;
  final double deg;
  final double at;

  late final double x = RadarPainter.rc.dx + r * math.cos(deg * math.pi / 180);
  late final double y = RadarPainter.rc.dy + r * math.sin(deg * math.pi / 180);

  double px = 0;
  double py = 0;
}

class DevicePage extends StatefulWidget {
  const DevicePage({super.key, required this.onConnected});

  final VoidCallback onConnected;

  @override
  State<DevicePage> createState() => _DevicePageState();
}

class _DevicePageState extends State<DevicePage>
    with SingleTickerProviderStateMixin {
  final Stopwatch _clock = Stopwatch();
  final BlinkState _blink = BlinkState();
  late final Ticker _ticker;

  final List<_Device> _devices = [
    _Device('iona-4f2a', 96, -55, 2.7),
    _Device('iona-91c7', 108, 158, 4.1),
    _Device('iona-b03e', 84, 62, 5.6),
  ];

  final List<bool> _announced = [false, false, false];

  int _sel = -1;
  int _phase = 0;
  bool _hint = false;
  double _selAt = -9;
  double _joyAt = -9;
  double _shakeAt = -9;
  double _pokeAt = -1e9;
  double _pox = 0;
  double _poy = 0;
  double _lx = 0;
  double _ly = 0;
  double _lastSec = 0;
  int _lastApp = -1;
  double _lastAppSec = -9;

  Timer? _hintTimer;
  Timer? _connectTimer;
  Timer? _doneTimer;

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
    _hintTimer?.cancel();
    _connectTimer?.cancel();
    _doneTimer?.cancel();
    _ticker.dispose();
    _blink.dispose();
    super.dispose();
  }

  void _tapDev(int i) {
    final sec = _sec;
    if (_phase != 0 || sec < _devices[i].at + .5) return;
    setState(() {
      _sel = i;
      _hint = false;
      _selAt = sec;
    });
  }

  void _connect() {
    if (_phase != 0) return;

    if (_sel < 0) {
      setState(() {
        _hint = true;
        _shakeAt = _sec;
      });
      _hintTimer?.cancel();
      _hintTimer = Timer(const Duration(milliseconds: 1800), () {
        if (mounted && _sel < 0) setState(() => _hint = false);
      });
      return;
    }

    setState(() => _phase = 1);
    _connectTimer = Timer(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      setState(() {
        _phase = 2;
        _joyAt = _sec;
      });
      _doneTimer = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) widget.onConnected();
      });
    });
  }

  Offset _dirTo(_Device d) {
    final vx = 37 + d.x - 199.5;
    final vy = 370 + d.y - 206;
    final n = math.sqrt(vx * vx + vy * vy);
    if (n == 0) return Offset.zero;
    return Offset(vx / n * 5, vy / n * 3.5);
  }

  void _poke(Offset local) {
    setState(() {
      _pokeAt = _now;
      _pox = local.dx - 80;
      _poy = local.dy - 80;
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final sec = _sec;
    final ti = sec / 2.4;
    final amp = eIO(iv(ti, .6, 1));
    final dt = clampD(sec - _lastSec, 0, .1);
    _lastSec = sec;

    for (var i = 0; i < _devices.length; i++) {
      if (!_announced[i] && sec >= _devices[i].at) {
        _announced[i] = true;
        _lastApp = i;
        _lastAppSec = sec;
      }
    }

    Offset target;
    if (_sel >= 0) {
      target = _dirTo(_devices[_sel]);
    } else if (_lastApp >= 0 && sec - _lastAppSec < 1.4) {
      target = _dirTo(_devices[_lastApp]);
    } else {
      target = Offset(
        2.2 * math.sin(sec * .8) + 1.2 * math.sin(sec * 1.9 + 1),
        1.4 * math.sin(sec * .6 + 2),
      );
    }
    final k = 1 - math.exp(-dt * 5);
    _lx += (target.dx - _lx) * k;
    _ly += (target.dy - _ly) * k;

    final pu = clampD((now - _pokeAt) / 1000);
    final pk = pu > 0 && pu < 1;
    final sq = pk ? math.sin(pu * math.pi * 3) * math.exp(-3.5 * pu) : 0.0;
    final pb = pu > 0 && pu < .35 ? math.sin(math.pi * pu / .35) : 0.0;

    final joy = clampD(sec - _joyAt);
    final ja = joy > 0 && joy < 1.4;
    final jn = joy / 1.4;
    final hop = ja
        ? math.sin(jn * math.pi * 3).abs() * math.exp(-2.5 * jn)
        : 0.0;
    final jb = ja ? .5 * math.sin(math.pi * clampD(jn * 1.3)) : 0.0;

    final b = math.max(_blink.value(now), math.max(pb, jb));
    final introS = .5 + .5 * eBack(iv(ti, 0, .6));
    final br = math.sin(sec * 1.7) * amp;

    for (final d in _devices) {
      d.px = d.x;
      d.py = d.y + 2 * math.sin(sec * 1.2 + _devices.indexOf(d) * 1.7);
    }

    final mode = _sel < 0 ? 0 : (_phase == 0 ? 1 : (_phase == 1 ? 2 : 3));
    final selU = clampD((sec - _selAt) / .5 * 2.5);

    final pe = eBack(iv(ti, .3, .85));
    final panelOpacity = eOut(iv(ti, .3, .6));
    final panelShake = piecewise(
      (sec - _shakeAt) / .52,
      const [0, .15, .35, .55, .75, 1],
      const [0, -5, 4, -3, 2, 0],
    );

    final message = _phase == 2
        ? 'done'
        : _phase == 1
        ? 'conn'
        : _hint
        ? 'hint'
        : 'idle';

    final be = eOut3(iv(ti, .6, 1));
    final buttonOpacity = clampD(iv(ti, .6, .95) * 1.3);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned.fill(child: ColoredBox(color: Colors.black)),
        Positioned(
          top: 101,
          left: 0,
          right: 0,
          child: Opacity(
            opacity: eOut(iv(ti, .15, .5)),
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
          left: 119.5,
          top: 126,
          width: 160,
          height: 160,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _poke(d.localPosition),
            child: CustomPaint(
              painter: DotCharacterPainter(
                grid: gMini,
                cx: 80,
                cy: 80,
                sec: sec,
                reveal: iv(ti, .02, .7),
                dotR: .9,
                fy: 3 * math.sin(sec * 1.1) * amp - 16 * hop,
                ang:
                    2.2 * math.pi / 180 * math.sin(sec * 1.25) * amp -
                    14 * math.pi / 180 * (1 - eOut(iv(ti, 0, .7))),
                sx: introS * (1 - .003 * br) * (1 - .03 * sq - .03 * hop),
                sy: introS * (1 + .012 * br) * (1 + .05 * sq + .06 * hop),
                lx: _lx,
                ly: _ly,
                b: b,
                pu: ja ? jn : (pk ? pu : 0),
                pox: ja ? 0 : _pox,
                poy: ja ? 0 : _poy,
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 326,
          height: 30,
          child: Opacity(
            opacity: eOut(iv(ti, .35, .7)),
            child: Stack(
              children: [
                _Message(
                  on: message == 'idle',
                  child: _DotsText(text: 'connect your device', sec: sec),
                ),
                _Message(
                  on: message == 'hint',
                  child: const _StatusText('pick a device first'),
                ),
                _Message(
                  on: message == 'conn',
                  child: _DotsText(text: 'connecting', sec: sec),
                ),
                _Message(
                  on: message == 'done',
                  child: const _StatusText('connected!'),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 37,
          top: 370,
          width: 327,
          height: 465,
          child: Opacity(
            opacity: panelOpacity,
            child: Transform.translate(
              offset: Offset(panelShake, (1 - pe) * 70),
              child: Transform.scale(
                scale: .92 + .08 * pe,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(54),
                  child: ColoredBox(
                    color: const Color(0xFF202020),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: RadarPainter(
                              sec: sec,
                              reveal: iv(ti, .4, 1),
                              mode: mode,
                              sel: _sel,
                              selU: selU,
                              devices: [
                                for (final d in _devices)
                                  RadarDevice(d.x, d.y, d.at),
                              ],
                            ),
                          ),
                        ),
                        for (var i = 0; i < _devices.length; i++)
                          ..._deviceWidget(i, sec),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 57,
          top: 725,
          width: 289,
          height: 86,
          child: Opacity(
            opacity: buttonOpacity,
            child: Transform.translate(
              offset: Offset(0, 60 * (1 - be)),
              child: ShinyButton(
                width: 289,
                loadingWidth: 150,
                height: 86,
                radius: 28,
                background: _sel >= 0 ? Colors.white : const Color(0xFF444444),
                foreground: _sel >= 0 ? Colors.black : Colors.white,
                shine: Colors.white.withValues(alpha: .16),
                shineDelay: 4,
                label: 'connect',
                fontWeight: FontWeight.w600,
                loading: _phase == 1,
                done: _phase == 2,
                locked: _phase != 0,
                onTap: _connect,
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _deviceWidget(int i, double sec) {
    final d = _devices[i];
    final age = sec - d.at;
    if (age <= 0) return const [];

    final pop = eBack(clampD(age / .6));
    final isSel = _sel == i;
    final sb = isSel
        ? 1 + .2 * math.sin(math.pi * clampD((sec - _selAt) / .5))
        : 1.0;
    final bp = (sec + i * 1.37) % 4.3;
    final bl = math.max(
      bp < .3 ? math.sin(math.pi * bp / .3) : 0.0,
      isSel ? .3 : 0.0,
    );
    final vx = RadarPainter.rc.dx - d.x;
    final vy = RadarPainter.rc.dy - d.y;
    final n = math.sqrt(vx * vx + vy * vy);
    final opacity = clampD(age / .25) * (_sel >= 0 && !isSel ? .55 : 1.0);

    return [
      Positioned(
        left: d.x - 40,
        top: d.py - 26,
        width: 80,
        height: 74,
        child: Opacity(
          opacity: opacity,
          child: Transform.scale(
            scale: pop * sb,
            alignment: const Alignment(0, -.3),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _tapDev(i),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 52,
                    height: 52,
                    child: CustomPaint(
                      painter: DotCharacterPainter(
                        grid: gDev,
                        cx: 26,
                        cy: 26,
                        sec: sec,
                        reveal: clampD(age / .7),
                        dotR: .85,
                        shim: .1,
                        lx: n == 0 ? 0 : vx / n * 6,
                        ly: n == 0 ? 0 : vy / n * 4,
                        b: bl,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    d.name,
                    maxLines: 1,
                    style: TextStyle(
                      color: isSel ? Colors.white : const Color(0xFF8C8C8C),
                      fontSize: 12,
                      height: 14 / 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: on ? 1 : 0,
      duration: const Duration(milliseconds: 350),
      child: AnimatedSlide(
        offset: on ? Offset.zero : const Offset(0, 8 / 30),
        duration: const Duration(milliseconds: 350),
        curve: Curves.ease,
        child: child,
      ),
    );
  }
}

class _StatusText extends StatelessWidget {
  const _StatusText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 22,
        height: 30 / 22,
      ),
    );
  }
}

class _DotsText extends StatelessWidget {
  const _DotsText({required this.text, required this.sec});

  final String text;
  final double sec;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text),
          for (var j = 0; j < 3; j++)
            TextSpan(
              text: '.',
              style: TextStyle(
                color: Colors.white.withValues(
                  alpha:
                      .25 +
                      .75 *
                          math
                              .pow(.5 + .5 * math.sin(sec * 4 - j * .9), 2)
                              .toDouble(),
                ),
              ),
            ),
        ],
      ),
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 22,
        height: 30 / 22,
      ),
    );
  }
}
