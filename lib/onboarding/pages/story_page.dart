import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../iona_math.dart';
import '../widgets/dot_character.dart';
import '../widgets/mini_character.dart';

class StoryWord {
  const StoryWord(this.text, this.color, this.tight, this.underline, this.idx);

  final String text;
  final Color? color;
  final bool tight;
  final bool underline;
  final int idx;
}

class StoryStep {
  const StoryStep({
    required this.top,
    required this.cx,
    required this.delay,
    required this.auto,
    required this.lines,
  });

  final double top;
  final double cx;
  final double delay;
  final double? auto;
  final List<List<StoryWord>> lines;
}

const _cBlue = Color(0xFF2C93C6);
const _cPurple = Color(0xFF9D16AC);
const _cGreen = Color(0xFF5DA013);

List<StoryWord> _parseLine(String line, int start) {
  final words = <StoryWord>[];
  var idx = start;
  for (final token in line.split(' ')) {
    var text = token;
    var tight = false;
    Color? color;
    var underline = false;

    if (text.startsWith('~')) {
      tight = true;
      text = text.substring(1);
    }
    if (text.length >= 2 && text[text.length - 2] == '@') {
      final code = text[text.length - 1];
      text = text.substring(0, text.length - 2);
      underline = true;
      color = switch (code) {
        'b' => _cBlue,
        'p' => _cPurple,
        'g' => _cGreen,
        _ => Colors.white,
      };
    }

    words.add(StoryWord(text, color, tight, underline, idx++));
  }
  return words;
}

List<StoryStep> _buildSteps() {
  final raw = <(double, double, double, double?, List<String>)>[
    (
      514.5,
      207,
      .9,
      5.8,
      ['Hi, I’m IONA@w your', 'personal assistant for', 'health support.'],
    ),
    (
      548,
      201,
      1.45,
      7.0,
      [
        'There are 3 other@w',
        'assistants here who are',
        'responsible for specific',
        'positions.',
      ],
    ),
    (
      546.5,
      200.5,
      1,
      7.2,
      [
        'This is IODI@b he’s in',
        'charge of iodine a very',
        'energetic little guy,',
        'sometimes a bit too',
        'much so.',
      ],
    ),
    (
      546.5,
      200.5,
      1,
      7.8,
      [
        'And this is VITA@p he’s the',
        'one in charge of',
        'vitamins. It’s best to',
        'check in with him fairly',
        'often, since he’s quite',
        'fond of sleeping.',
      ],
    ),
    (
      546.5,
      200.5,
      1,
      9.6,
      [
        'And last but not least',
        'IRON@g ~. This little guy is in',
        'charge of all things "iron"',
        'as the name suggests',
        'and he’s a very no-',
        'nonsense fellow he',
        'speaks briefly and to the',
        'point.',
      ],
    ),
    (
      546.5,
      200.5,
      1,
      null,
      [
        'These three little ones',
        'will help you support and',
        'improve your body, and',
        'I’ll keep an eye on them',
        'to make sure they don’t',
        'mess anything up.',
      ],
    ),
  ];

  final result = <StoryStep>[];
  for (final r in raw) {
    var idx = 0;
    final lines = <List<StoryWord>>[];
    for (final line in r.$5) {
      final words = _parseLine(line, idx);
      idx += words.length;
      lines.add(words);
    }
    result.add(
      StoryStep(top: r.$1, cx: r.$2, delay: r.$3, auto: r.$4, lines: lines),
    );
  }
  return result;
}

class StoryPage extends StatefulWidget {
  const StoryPage({super.key, required this.onDevice, this.initialStep = 0});

  final VoidCallback onDevice;
  final int initialStep;

  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage>
    with SingleTickerProviderStateMixin {
  final Stopwatch _clock = Stopwatch();
  final BlinkState _blink = BlinkState();
  late final Ticker _ticker;
  late final List<StoryStep> _steps = _buildSteps();

  int _step = 0;
  late List<double> _ss;
  double _lastSec = 0;

  double _pokeAt = -1e9;
  double _pox = 0;
  double _poy = 0;
  double _lx = 0;
  double _ly = 0;
  double _mainY = 405;

  final List<double> _tapAt = [-9, -9, -9];
  final List<Offset> _miniPos = [Offset.zero, Offset.zero, Offset.zero];

  double _goAt = -9;
  bool _goDown = false;
  double _goScale = 1;
  Timer? _goTimer;

  static const _goRect = Rect.fromLTWH(290, 796, 112, 78);

  double get _now => _clock.elapsedMilliseconds.toDouble();
  double get _sec => _now / 1000;

  @override
  void initState() {
    super.initState();
    _step = widget.initialStep.clamp(0, 5);
    _ss = List<double>.generate(6, (k) => k < _step ? -10 : 0);
    _clock.start();
    _blink.start(() => _now);
    _ticker = createTicker((_) {
      if (!mounted) return;
      final sec = _sec;
      final auto = _steps[_step].auto;
      if (auto != null && sec - _ss[_step] > auto) {
        _advance();
      } else {
        setState(() {});
      }
    })..start();
  }

  @override
  void dispose() {
    _goTimer?.cancel();
    _ticker.dispose();
    _blink.dispose();
    super.dispose();
  }

  void _advance() {
    if (_step >= 5) return;
    final sec = _sec;
    setState(() {
      _step++;
      _ss[_step] = sec;
    });
  }

  MiniPose _curMini(int i, double tStep) {
    final b = _poses[_step]![i];
    if (_step <= 1) return b;
    final a = _poses[_step - 1]![i];
    final u = eIOc(clampD(tStep / .8));
    double l(double p, double q) => p + (q - p) * u;
    return MiniPose(
      l(a.x, b.x),
      l(a.y, b.y),
      l(a.t, b.t),
      l(a.w, b.w),
      [for (var k = 0; k < 4; k++) l(a.e1[k], b.e1[k])],
      [for (var k = 0; k < 4; k++) l(a.e2[k], b.e2[k])],
    );
  }

  void _pointerDown(PointerDownEvent event) {
    final p = event.localPosition;
    final sec = _sec;
    final tStep = sec - _ss[_step];

    if (_step == 5 && _goRect.contains(p)) return;

    if (_step >= 1) {
      for (var i = 0; i < 3; i++) {
        final q = _miniPos[i];
        if ((p.dx - q.dx).abs() < 34 &&
            (p.dy - q.dy).abs() < 34 &&
            sec - _ss[1] > 1.8) {
          setState(() => _tapAt[i] = sec);
          return;
        }
      }
    }

    if ((p - Offset(200.5, _mainY)).distance < 62) {
      setState(() {
        _pokeAt = _now;
        _pox = p.dx - 200.5;
        _poy = p.dy - _mainY;
      });
      return;
    }

    if (_step < 5 && tStep > 1.5) _advance();
  }

  void _goTap() {
    if (_step != 5 || _goAt > 0) return;
    final sec = _sec;
    setState(() => _goAt = sec);
    _goTimer = Timer(const Duration(milliseconds: 550), () {
      if (mounted) widget.onDevice();
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final sec = _sec;
    final tStep = sec - _ss[_step];
    final amp = eIO(clampD(sec - 1));
    final dt = clampD(sec - _lastSec, 0, .1);
    _lastSec = sec;

    final mv = _step >= 1 ? clampD((sec - _ss[1]) / 1.0) : 0.0;
    final me = eIOBack(mv);
    final my3 = 405 + (344.5 - 405) * me;
    _mainY = my3;
    final stretch = (_step >= 1 && mv < 1) ? math.sin(math.pi * mv) : 0.0;

    // ── слова ──
    var talk = 0.0;
    var wr = 0.0;
    final lineWidgets = <Widget>[];
    for (var s = 0; s < _steps.length; s++) {
      final st = _steps[s];
      final visible = s == _step || s == _step - 1;
      for (var li = 0; li < st.lines.length; li++) {
        final words = st.lines[li];
        final row = <Widget>[];
        for (final w in words) {
          var a = 0.0;
          var ul = 0.0;
          var dy = 0.0;

          if (visible) {
            final cur = s == _step;
            final tShown = cur ? tStep : _ss[s + 1] - _ss[s];
            final start = st.delay + w.idx * .1;
            final e = clampD((tShown - start) / .5);
            final ex = cur ? 0.0 : clampD((tStep - w.idx * .035) / .35);
            a = eOut(e) * (1 - ex * ex);
            dy = (1 - eOut3(e)) * 16 - ex * 12;
            ul = eOut(clampD((tShown - start - .35) / .6)) * (1 - ex);

            if (cur) {
              final ta = tStep - start;
              if (ta > 0 && ta < .18) {
                talk += math.sin(math.pi * ta / .18);
              }
              if (w.underline) {
                final ru = (tStep - start - .35) / 1.1;
                if (ru > 0 && ru < 1) wr = ru;
              }
            }
          }

          final color = w.color ?? Colors.white;
          Widget word = Stack(
            clipBehavior: Clip.none,
            children: [
              Text(
                w.text,
                style: TextStyle(
                  color: color,
                  fontSize: 22,
                  height: 29 / 22,
                  fontWeight: FontWeight.w400,
                ),
              ),
              if (w.underline)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 27.8,
                  height: 1.5,
                  child: Transform.scale(
                    scaleX: ul,
                    alignment: Alignment.centerLeft,
                    child: ColoredBox(color: color),
                  ),
                ),
            ],
          );
          word = Opacity(
            opacity: a,
            child: Transform.translate(offset: Offset(0, dy), child: word),
          );

          if (row.isNotEmpty && !w.tight) {
            row.add(const SizedBox(width: 5.6));
          }
          row.add(word);
        }

        lineWidgets.add(
          Positioned(
            left: st.cx - 300,
            top: st.top + li * 29,
            width: 600,
            height: 29,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: row,
            ),
          ),
        );
      }
    }
    talk = math.min(1.2, talk);

    // ── главный персонаж ──
    final pu = clampD((now - _pokeAt) / 1000);
    final pk = pu > 0 && pu < 1;
    final sq = pk ? math.sin(pu * math.pi * 3) * math.exp(-3.5 * pu) : 0.0;
    final pb = pu > 0 && pu < .35 ? math.sin(math.pi * pu / .35) : 0.0;
    final b = math.max(_blink.value(now), pb);

    final introS = .5 + .5 * eBack(clampD(sec / .8));
    final introA = -14 * math.pi / 180 * (1 - eOut(clampD(sec / .7)));
    final br = math.sin(sec * 1.7) * amp;

    Offset target;
    if (_step == 1 && tStep > .9 && tStep < 3.4) {
      target = const Offset(0, 5);
    } else if (_step >= 2 && _step <= 4 && tStep > .5) {
      final m = _poses[_step]![_step - 2];
      final vx = m.x - 200.5;
      final vy = m.y - 344.5;
      final n = math.sqrt(vx * vx + vy * vy);
      target = n == 0 ? Offset.zero : Offset(vx / n * 5.5, vy / n * 4);
    } else if (_step == 5) {
      target = Offset(6 * math.sin(sec * 1.1), 3.5 + .8 * math.sin(sec * .7));
    } else {
      target = Offset(
        2.2 * math.sin(sec * .8) + 1.2 * math.sin(sec * 1.9 + 1),
        1.4 * math.sin(sec * .6 + 2),
      );
    }
    final k = 1 - math.exp(-dt * 5);
    _lx += (target.dx - _lx) * k;
    _ly += (target.dy - _ly) * k;

    // ── три помощника ──
    final minis = <MiniDrawData>[];
    if (_step >= 1) {
      final t1 = sec - _ss[1];
      final act = (_step >= 2 && _step <= 4) ? _step - 2 : -1;
      for (var i = 0; i < 3; i++) {
        final a = t1 - (1 + i * .22);
        if (a <= 0) continue;

        final cur = _curMini(i, tStep);
        _miniPos[i] = Offset(cur.x, cur.y);

        final pop = eBack(clampD(a / .6));
        final drop = -(1 - eOut3(clampD(a / .7))) * 70;

        var gr = 0.0;
        if (_step >= 2) {
          final delay = _step == 5 ? .5 + i * .18 : .5;
          final ga = tStep - delay;
          if ((_step == 5 || i == act) && ga > 0 && ga < .7) {
            gr = math.sin(math.pi * ga / .7);
          }
        }

        final waveOn = _step == 1 || _step == 5 || i == act;
        final wv = ((tStep - 3.4) % 4.6 + 4.6) % 4.6 - i * .2;
        final hop = (waveOn && tStep > 3.4 && wv >= 0 && wv < .55)
            ? math.sin(math.pi * wv / .55)
            : 0.0;

        final ta = sec - _tapAt[i];
        final tap = (ta >= 0 && ta < .5) ? math.sin(math.pi * ta / .5) : 0.0;
        final bp = (sec + i * 1.6) % 4.7;
        final mb = bp < .28 ? math.sin(math.pi * bp / .28) : 0.0;
        final bb = math.sin(sec * 1.9 + i * 1.3);
        final land = (a > .35 && a < .75)
            ? math.sin(math.pi * (a - .35) / .4)
            : 0.0;

        final glow = clampD(
          cur.t * (.85 + .15 * math.sin(sec * 2.2 + i * 1.3)) +
              .5 * gr * cur.t +
              .4 * tap * cur.t,
          0,
          1.4,
        );
        final calm = .4 + .6 * (1 - cur.t);

        minis.add(
          MiniDrawData(
            index: i,
            x: cur.x,
            y: cur.y,
            w: cur.w,
            opacity: clampD(a / .2),
            dy:
                drop -
                10 * hop -
                14 * tap -
                12 * gr +
                2 * math.sin(sec * 1.2 + i),
            sx: pop * (1 - .004 * bb + .04 * land - .03 * tap + .04 * gr),
            sy: pop * (1 + .012 * bb - .06 * land + .05 * tap + .06 * gr),
            lx: 2.2 * calm * math.sin(sec * .7 + i * 1.7),
            ly: 1.4 * calm * math.sin(sec * .5 + i),
            blink: mb,
            widen: math.max(tap, .6 * gr),
            tint: cur.t,
            glow: glow,
            e1: cur.e1,
            e2: cur.e2,
          ),
        );
      }
    }

    // ── GO ──
    final goVisible = _step == 5;
    final gi = goVisible ? eOut(clampD((tStep - 1.8) / .7)) : 0.0;
    final flare = _goAt > 0
        ? math.sin(math.pi * clampD((sec - _goAt) / .7))
        : 0.0;
    final glowPulse = 1 + .1 * math.sin(sec * 1.6);
    final glowOpacity = clampD(gi * (glowPulse + .9 * flare) / 2);
    _goScale += ((_goDown ? .88 : 1) - _goScale) * (1 - math.exp(-dt * 18));

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _pointerDown,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned.fill(child: ColoredBox(color: Colors.black)),
          Positioned(
            top: 106,
            left: 0,
            right: 0,
            child: Opacity(
              opacity: eOut(clampD((sec - .1) / .5)),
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
            left: 0,
            top: 380,
            width: 402,
            height: 200,
            child: CustomPaint(painter: MiniCharactersPainter(minis)),
          ),
          Positioned(
            left: 120.5,
            top: 325,
            width: 160,
            height: 160,
            child: Transform.translate(
              offset: Offset(0, my3 - 405),
              child: CustomPaint(
                painter: DotCharacterPainter(
                  grid: gMini,
                  cx: 80,
                  cy: 80,
                  sec: sec,
                  reveal: clampD((sec - .1) / .9),
                  dotR: .9,
                  fy: 3 * math.sin(sec * 1.1) * amp - 1.6 * talk,
                  ang:
                      2.2 * math.pi / 180 * math.sin(sec * 1.25) * amp + introA,
                  sx:
                      introS *
                      (1 - .003 * br) *
                      (1 - .03 * sq - .04 * stretch + .01 * talk),
                  sy:
                      introS *
                      (1 + .012 * br) *
                      (1 + .05 * sq + .07 * stretch - .02 * talk),
                  lx: _lx,
                  ly: _ly,
                  b: b,
                  pu: pk ? pu : wr,
                  pox: pk ? _pox : 0,
                  poy: pk ? _poy : 0,
                ),
              ),
            ),
          ),
          ...lineWidgets,
          Positioned(
            left: 218,
            top: 720,
            width: 250,
            height: 250,
            child: IgnorePointer(
              child: Opacity(
                opacity: goVisible ? glowOpacity : 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Colors.white.withValues(alpha: .26),
                        Colors.white.withValues(alpha: .142),
                        Colors.white.withValues(alpha: .048),
                        Colors.white.withValues(alpha: 0),
                      ],
                      stops: const [0, .34, .68, 1],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 290,
            top: 796,
            width: 112,
            height: 78,
            child: IgnorePointer(
              ignoring: !goVisible,
              child: Opacity(
                opacity: goVisible ? gi : 0,
                child: Transform.translate(
                  offset: Offset(0, (1 - gi) * 14 + 2 * math.sin(sec * 1.4)),
                  child: Transform.scale(
                    scale: _goScale * (1 + .12 * flare),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) => setState(() => _goDown = true),
                      onTapUp: (_) => setState(() => _goDown = false),
                      onTapCancel: () => setState(() => _goDown = false),
                      onTap: _goTap,
                      child: const Stack(
                        children: [
                          Positioned(
                            left: 39,
                            top: 23.5,
                            child: Text(
                              'GO',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                height: 29 / 22,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final _poses = <List<MiniPose>?>[
  null,
  const [
    MiniPose(119.5, 476, 0, 68, [4, -15, 8, 21], [15.5, -15, 7, 21]),
    MiniPose(206.5, 476, 0, 68, [-7, -17, 8, 13], [6.5, -17, 7, 13]),
    MiniPose(293.5, 476, 0, 68, [-14, -12.5, 8, 18], [-2.5, -12.5, 7, 18]),
  ],
  const [
    MiniPose(112, 456, 1, 69, [-7, -.5, 7, 18], [6, -1, 7, 18]),
    MiniPose(200.5, 459, 0, 68, [-15, -7, 8, 13], [-2.5, -7, 7, 13]),
    MiniPose(286.5, 459, 0, 68, [-19, -9.5, 8, 18], [-7.5, -9.5, 7, 18]),
  ],
  const [
    MiniPose(119.5, 475, 0, 68, [4, -11, 8, 21], [15.5, -11, 7, 21]),
    MiniPose(200.5, 457, 1, 68, [-5, -1, 8, 13], [7.5, -1, 7, 13]),
    MiniPose(281.5, 475, 0, 68, [-15, -9.5, 8, 18], [-3.5, -9.5, 7, 18]),
  ],
  const [
    MiniPose(116.5, 476, 0, 68, [10, -10, 8, 21], [21.5, -10, 7, 21]),
    MiniPose(203.5, 476, 0, 68, [5, -10, 8, 13], [18.5, -10, 7, 13]),
    MiniPose(290, 456, 1, 69, [-8, -1.5, 11, 18], [8.5, -1.5, 10, 18]),
  ],
  const [
    MiniPose(113, 486, 1, 65, [-5.5, -1, 7, 18], [7.5, -1.5, 7, 19]),
    MiniPose(198.5, 486, 1, 68, [-6, -1.5, 8, 13], [6.5, -1.5, 7, 13]),
    MiniPose(286, 486, 1, 69, [-8.5, -2, 11, 18], [8, -2, 10, 18]),
  ],
];
