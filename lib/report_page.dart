import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_settings.dart';

/// Цветовые схемы из макета: синяя, фиолетовая, зелёная.
class AccentTheme {
  final Color edge; // яркий цвет по краям кнопки
  final Color core; // тёмный центр кнопки
  final Color glow; // свечение в карточке "серия"
  final Color chip; // цвет "рожиц"
  final Color buttonText;

  const AccentTheme({
    required this.edge,
    required this.core,
    required this.glow,
    required this.chip,
    this.buttonText = Colors.white,
  });

  static const blue = AccentTheme(
    edge: Color(0xFF4A5BFF),
    core: Color(0xFF1A0FC8),
    glow: Color(0xFF2010E0),
    chip: Color(0xFF2A8FC4),
  );

  static const purple = AccentTheme(
    edge: Color(0xFFD94BE0),
    core: Color(0xFF8A00B0),
    glow: Color(0xFF8A00A8),
    chip: Color(0xFFC03FD8),
  );

  static const green = AccentTheme(
    edge: Color(0xFFB6F03C),
    core: Color(0xFF4E9A1A),
    glow: Color(0xFF6BBF2A),
    chip: Color(0xFF9BE03A),
    buttonText: Color(0xFF2E5A10),
  );
}

const _bg = Colors.black;
const _panel = Color(0xFF202020);
const _card = Color(0xFF141414);
const _cell = Color(0xFFD9D9D9);
const _bar = Color(0xFF242424);
const _days = ['ПН', 'ВТ', 'СР', 'ЧТ', 'ПТ', 'СБ', 'ВС'];
const _pixel = 'PressStart2P';

// Кадр макета: 252 × 620, как и остальные экраны проекта.
const _designW = 252.0;
const _designH = 700.0;

// Длительность вступительной анимации.
const _introMs = 1700;

/// Значение сегмента [begin, end] внутри общего прогресса [t] (0..1).
double _segValue(double t, double begin, double end) {
  if (t <= begin) return 0;
  if (t >= end) return 1;
  return Curves.easeOutCubic.transform((t - begin) / (end - begin));
}

enum _Period { week, twoWeeks, month }

const _periodLabels = {
  _Period.week: '7 дней',
  _Period.twoWeeks: '14 дней',
  _Period.month: '30 дней',
};

int _periodDays(_Period period) => switch (period) {
  _Period.week => 7,
  _Period.twoWeeks => 14,
  _Period.month => 30,
};

List<double> _demoDoses(int count, int seed) {
  final rnd = math.Random(seed);
  return List<double>.generate(count, (_) {
    if (rnd.nextInt(6) == 0) return 0;
    return (0.2 + rnd.nextDouble() * 0.8 * rnd.nextDouble()).clamp(0.0, 1.0);
  });
}

int _doseAmount(double dose) {
  final ml = (dose * 250).round();
  return appUnits.value == 'oz' ? (ml / 29.5735).round() : ml;
}

/// Плавное появление: прозрачность + лёгкий сдвиг снизу и масштаб.
class _Intro extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;
  final double dy;
  final double from;

  const _Intro({
    required this.animation,
    required this.child,
    this.dy = 0.08,
    this.from = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = child;
    if (from != 1.0) {
      content = ScaleTransition(
        scale: Tween<double>(begin: from, end: 1).animate(animation),
        child: content,
      );
    }
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset(0, dy),
          end: Offset.zero,
        ).animate(animation),
        child: content,
      ),
    );
  }
}

/// Страница отчёта: календарь месяца, недельные бары, серия и расход.
class ReportPage extends StatefulWidget {
  final AccentTheme theme;
  final String month;
  final int daysInMonth;
  final int startWeekday; // 0 = ПН ... 6 = ВС
  final List<double> weekValues; // 0..1 для каждого дня недели
  final List<double> dayDoses; // 0..1 приём дозы по каждому дню месяца
  final int streak;
  final double usedPercent; // 0..100
  final VoidCallback? onBack;
  final VoidCallback? onReport;

  const ReportPage({
    super.key,
    this.theme = AccentTheme.blue,
    this.month = 'NOVEMBER',
    this.daysInMonth = 30,
    this.startWeekday = 0,
    this.weekValues = const [0, 0, 0, 0, 0, 0, 0],
    this.dayDoses = const [],
    this.streak = 0,
    this.usedPercent = 0,
    this.onBack,
    this.onReport,
  });

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> with TickerProviderStateMixin {
  late final AnimationController _intro;
  late final AnimationController _loop;

  late final Animation<double> _headerA = _seg(0.00, 0.28);
  late final Animation<double> _monthA = _seg(0.06, 0.36);
  late final Animation<double> _panelA = _seg(0.10, 0.48);
  late final Animation<double> _calA = _seg(0.18, 0.42);
  late final Animation<double> _barsA = _seg(0.30, 0.54);
  late final Animation<double> _lowA = _seg(0.44, 0.68);
  late final Animation<double> _btnA = _seg(0.62, 0.92);
  late final Animation<double> _streakA = _seg(0.50, 1.00);
  late final Animation<double> _percentA = _seg(0.52, 1.00);

  Animation<double> _seg(double begin, double end) => CurvedAnimation(
    parent: _intro,
    curve: Interval(begin, end, curve: Curves.easeOutCubic),
  );

  _Period _period = _Period.month;
  late final List<double> _allDoses;

  List<double> get _doses {
    final count = _periodDays(_period);
    if (widget.dayDoses.isNotEmpty) {
      return widget.dayDoses.length >= count
          ? widget.dayDoses.sublist(widget.dayDoses.length - count)
          : widget.dayDoses;
    }
    return _allDoses.sublist(_allDoses.length - count);
  }

  int get _startWeekday {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: _doses.length - 1));
    return first.weekday - 1;
  }

  List<double> get _bars {
    final sums = List<double>.filled(7, 0);
    final counts = List<int>.filled(7, 0);
    final doses = _doses;
    for (var i = 0; i < doses.length; i++) {
      final col = (_startWeekday + i) % 7;
      sums[col] += doses[i];
      counts[col]++;
    }
    return List<double>.generate(
      7,
      (i) => counts[i] == 0 ? 0 : sums[i] / counts[i],
    );
  }

  int get _streak {
    var n = 0;
    for (final dose in _doses.reversed) {
      if (dose <= 0.01) break;
      n++;
    }
    return n;
  }

  double get _usedPercent =>
      _doses.isEmpty
          ? 0
          : _doses.reduce((a, b) => a + b) / _doses.length * 100;

  @override
  void initState() {
    super.initState();
    _allDoses = _demoDoses(30, widget.theme.edge.toARGB32());
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _introMs),
    )..forward();
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // как и на главном экране: рисуем по кадру 252 px и растягиваем по ширине
    final w = math.min(mq.size.width, 480.0);
    final s = w / _designW;
    final topPad = math.max(mq.padding.top, 8.0);

    return Scaffold(
      backgroundColor: _bg,
      body: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: w,
          child: SingleChildScrollView(
            padding: EdgeInsets.only(top: topPad),
            child: SizedBox(
              height: _designH * s,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── шапка: назад + месяц ──
                  _Intro(
                    animation: _headerA,
                    dy: 0.3,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(8 * s, 8 * s, 8 * s, 0),
                      child: _BackButton(s: s, onTap: widget.onBack),
                    ),
                  ),
                  SizedBox(height: 30 * s),
                  _Intro(
                    animation: _monthA,
                    dy: 0.35,
                    child: Padding(
                      padding: EdgeInsets.only(left: 24 * s),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.month,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11 * s,
                              letterSpacing: 0.5 * s,
                            ),
                          ),
                          AnimatedBuilder(
                            animation: _loop,
                            builder: (context, child) {
                              final t = math.sin(_loop.value * 2 * math.pi);
                              return Transform.translate(
                                offset: Offset(0, 0.8 * s * t),
                                child: Transform.rotate(
                                  angle: 0.08 * t,
                                  child: child,
                                ),
                              );
                            },
                            child: Icon(
                              Icons.keyboard_arrow_down,
                              color: Colors.white,
                              size: 16 * s,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 4 * s),
                  _Intro(
                    animation: _monthA,
                    dy: 0.1,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 18 * s),
                      child: SizedBox(
                        height: 30 * s,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              for (final period in _Period.values)
                                Padding(
                                  padding: EdgeInsets.only(right: 6 * s),
                                  child: ChoiceChip(
                                    label: Text(
                                      _periodLabels[period]!,
                                      style: TextStyle(
                                        color: _period == period
                                            ? Colors.white
                                            : Colors.white54,
                                        fontSize: 10 * s,
                                      ),
                                    ),
                                    selected: _period == period,
                                    showCheckmark: false,
                                    backgroundColor: _card,
                                    selectedColor: widget.theme.core,
                                    side: BorderSide.none,
                                    labelPadding: EdgeInsets.symmetric(
                                      horizontal: 7 * s,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    onSelected: (_) {
                                      feedbackTap();
                                      setState(() => _period = period);
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 4 * s),

                  // ── панель ──
                  Expanded(
                    child: _Intro(
                      animation: _panelA,
                      dy: 0.05,
                      from: 0.985,
                      child: Container(
                        margin: EdgeInsets.symmetric(horizontal: 10 * s),
                        padding: EdgeInsets.fromLTRB(
                          4 * s,
                          21 * s,
                          4 * s,
                          14 * s,
                        ),
                        decoration: BoxDecoration(
                          color: _panel,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(28 * s),
                          ),
                        ),
                        child: Column(
                          children: [
                            _Intro(
                              animation: _panelA,
                              dy: 0.05,
                              child: _SummaryCard(
                                s: s,
                                theme: widget.theme,
                                text:
                                    '≈ ${_doseAmount(_doses.fold<double>(0, (a, b) => a + b))} '
                                    '${appUnits.value} · '
                                    '${_doses.where((d) => d > 0.01).length}/${_doses.length} '
                                    'дней · '
                                    '${_doseAmount(_doses.isEmpty ? 0 : _doses.fold<double>(0, (a, b) => a + b) / _doses.length)} '
                                    '${appUnits.value}/день',
                              ),
                            ),
                            SizedBox(height: 9 * s),
                            _Intro(
                              animation: _calA,
                              dy: 0.05,
                              child: _CalendarCard(
                                s: s,
                                daysInMonth: _doses.length,
                                startWeekday: _startWeekday,
                                theme: widget.theme,
                                dayDoses: _doses,
                                intro: _intro,
                                loop: _loop,
                              ),
                            ),
                            SizedBox(height: 11 * s),
                            _Intro(
                              animation: _barsA,
                              dy: 0.05,
                              child: _BarsCard(
                                s: s,
                                values: _bars,
                                intro: _intro,
                                loop: _loop,
                              ),
                            ),
                            SizedBox(height: 11 * s),
                            _Intro(
                              animation: _lowA,
                              dy: 0.05,
                              child: SizedBox(
                                height: 119 * s,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: _StreakCard(
                                        s: s,
                                        theme: widget.theme,
                                        streak: _streak,
                                        intro: _intro,
                                        loop: _loop,
                                        countA: _streakA,
                                      ),
                                    ),
                                    SizedBox(width: 4 * s),
                                    Expanded(
                                      child: _UsageCard(
                                        s: s,
                                        theme: widget.theme,
                                        percent: _usedPercent,
                                        intro: _intro,
                                        loop: _loop,
                                        countA: _percentA,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Spacer(),
                            _ReportButton(
                              s: s,
                              theme: widget.theme,
                              intro: _btnA,
                              loop: _loop,
                              onTap: widget.onReport,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _label(double s, [double size = 9]) => TextStyle(
  color: Colors.white,
  fontSize: size * s,
  letterSpacing: 0.2 * s,
  height: 1.2,
);

class _SummaryCard extends StatelessWidget {
  final double s;
  final AccentTheme theme;
  final String text;

  const _SummaryCard({
    required this.s,
    required this.theme,
    required this.text,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        height: 40 * s,
        padding: EdgeInsets.symmetric(horizontal: 13 * s),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(18 * s),
        ),
        child: Row(
          children: [
            Icon(
              Icons.local_drink_outlined,
              size: 16 * s,
              color: theme.edge,
            ),
            SizedBox(width: 9 * s),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 9 * s,
                  letterSpacing: 0.2 * s,
                ),
              ),
            ),
          ],
        ),
      );
}

class _BackButton extends StatefulWidget {
  final double s;
  final VoidCallback? onTap;
  const _BackButton({required this.s, this.onTap});

  @override
  State<_BackButton> createState() => _BackButtonState();
}

class _BackButtonState extends State<_BackButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOut,
          width: 48 * s,
          height: 48 * s,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _hover
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.transparent,
          ),
          child: Icon(Icons.chevron_left, color: Colors.white, size: 26 * s),
        ),
      ),
    );
  }
}

class _CalendarCard extends StatelessWidget {
  final double s;
  final int daysInMonth;
  final int startWeekday;
  final AccentTheme theme;
  final List<double> dayDoses;
  final Animation<double> intro;
  final Animation<double> loop;
  const _CalendarCard({
    required this.s,
    required this.daysInMonth,
    required this.startWeekday,
    required this.theme,
    required this.dayDoses,
    required this.intro,
    required this.loop,
  });

  int _count(int col) {
    var n = 0;
    for (var d = 0; d < daysInMonth; d++) {
      if ((startWeekday + d) % 7 == col) n++;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final counts = List<int>.generate(7, _count);
    final total = counts.fold<int>(0, (a, b) => a + b);

    return Container(
      width: double.infinity,
      height: 119 * s,
      padding: EdgeInsets.fromLTRB(13 * s, 15 * s, 13 * s, 19 * s),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(24 * s),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(7, (col) {
          var before = 0;
          for (var c = 0; c < col; c++) {
            before += counts[c];
          }
          // день месяца, с которого начинается эта колонка
          final firstDay = (col - startWeekday + 7) % 7;
          return SizedBox(
            width: 28 * s,
            child: Column(
              children: [
                AnimatedBuilder(
                  animation: intro,
                  builder: (context, child) => Opacity(
                    opacity: _segValue(intro.value, 0.18, 0.42),
                    child: child,
                  ),
                  child: Text(_days[col], style: _label(s)),
                ),
                SizedBox(height: 6 * s),
                for (var i = 0; i < counts[col]; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == counts[col] - 1 ? 0 : 3 * s,
                    ),
                    child: _CalendarDot(
                      s: s,
                      theme: theme,
                      dose: _doseFor(firstDay + i * 7),
                      intro: intro,
                      loop: loop,
                      order: before + i,
                      total: total,
                    ),
                  ),
                // Выравниваем высоту колонок
                for (var i = counts[col]; i < 5; i++) SizedBox(height: 14 * s),
              ],
            ),
          );
        }),
      ),
    );
  }

  double _doseFor(int day) {
    if (day < 0 || day >= dayDoses.length) return 0;
    return dayDoses[day].clamp(0.0, 1.0);
  }
}

/// Цвет квадрата дня: без дозы — нейтральный, с дозой — от тёмного ядра
/// к яркому краю градиента текущей страницы.
Color _doseColor(AccentTheme theme, double dose, double flow) {
  if (dose <= 0.001) return _cell;
  final base = Color.lerp(theme.core, theme.edge, dose)!;
  return Color.lerp(base, theme.edge, 0.14 * dose * flow)!;
}

class _CalendarDot extends StatelessWidget {
  final double s;
  final AccentTheme theme;
  final double dose;
  final Animation<double> intro;
  final Animation<double> loop;
  final int order;
  final int total;
  const _CalendarDot({
    required this.s,
    required this.theme,
    required this.dose,
    required this.intro,
    required this.loop,
    required this.order,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final begin = 0.24 + (total == 0 ? 0.0 : 0.40 * order / total);
    final end = math.min(begin + 0.20, 1.0);

    return AnimatedBuilder(
      animation: Listenable.merge([intro, loop]),
      builder: (context, _) {
        final t = _segValue(intro.value, begin, end);
        final scale = 0.35 + 0.65 * Curves.easeOutBack.transform(t);
        // лёгкая волна градиента по календарю
        final flow =
            0.5 + 0.5 * math.sin(loop.value * 2 * math.pi * 0.5 - order * 0.55);
        final color = _doseColor(theme, dose, flow);

        return Opacity(
          opacity: t,
          child: Transform.scale(
            scale: scale,
            child: Container(
              width: 11 * s,
              height: 11 * s,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3 * s),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BarsCard extends StatelessWidget {
  final double s;
  final List<double> values;
  final Animation<double> intro;
  final Animation<double> loop;
  const _BarsCard({
    required this.s,
    required this.values,
    required this.intro,
    required this.loop,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 119 * s,
      padding: EdgeInsets.fromLTRB(13 * s, 14 * s, 13 * s, 28 * s),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(24 * s),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(7, (i) {
          final v = (i < values.length ? values[i] : 0.0).clamp(0.0, 1.0);
          return SizedBox(
            width: 28 * s,
            child: Column(
              children: [
                _Bar(s: s, value: v, index: i, intro: intro, loop: loop),
                SizedBox(height: 4 * s),
                AnimatedBuilder(
                  animation: intro,
                  builder: (context, child) => Opacity(
                    opacity: _segValue(intro.value, 0.32, 0.56),
                    child: child,
                  ),
                  child: Text(_days[i], style: _label(s)),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final double s;
  final double value;
  final int index;
  final Animation<double> intro;
  final Animation<double> loop;
  const _Bar({
    required this.s,
    required this.value,
    required this.index,
    required this.intro,
    required this.loop,
  });

  @override
  Widget build(BuildContext context) {
    final begin = 0.30 + index * 0.030;
    final end = math.min(begin + 0.30, 1.0);

    return AnimatedBuilder(
      animation: Listenable.merge([intro, loop]),
      builder: (context, _) {
        final grow = _segValue(intro.value, begin, end);
        final wave = math.sin(loop.value * 2 * math.pi + index * 0.9);
        final factor = (value * grow * (1 + 0.03 * grow * wave)).clamp(
          0.0,
          1.0,
        );
        return Container(
          width: 21 * s,
          height: 61 * s,
          decoration: BoxDecoration(
            color: _bar,
            borderRadius: BorderRadius.circular(6 * s),
          ),
          alignment: Alignment.bottomCenter,
          child: FractionallySizedBox(
            heightFactor: factor,
            widthFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _cell,
                borderRadius: BorderRadius.circular(6 * s),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StreakCard extends StatelessWidget {
  final double s;
  final AccentTheme theme;
  final int streak;
  final Animation<double> intro;
  final Animation<double> loop;
  final Animation<double> countA;
  const _StreakCard({
    required this.s,
    required this.theme,
    required this.streak,
    required this.intro,
    required this.loop,
    required this.countA,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(22 * s),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -20 * s,
            bottom: -20 * s,
            child: AnimatedBuilder(
              animation: Listenable.merge([intro, loop]),
              builder: (context, _) {
                final reveal = _segValue(intro.value, 0.44, 0.70);
                final pulse = 0.5 + 0.5 * math.sin(loop.value * 2 * math.pi);
                return Opacity(
                  opacity: reveal,
                  child: Transform.scale(
                    scale: 0.9 + 0.18 * pulse,
                    child: Container(
                      width: 90 * s,
                      height: 90 * s,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            theme.glow.withValues(alpha: 0.55 + 0.35 * pulse),
                            theme.glow.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(13 * s, 15 * s, 13 * s, 15 * s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedBuilder(
                  animation: intro,
                  builder: (context, child) => Opacity(
                    opacity: _segValue(intro.value, 0.44, 0.66),
                    child: child,
                  ),
                  child: Text('СЕРИЯ', style: _label(s, 10)),
                ),
                const Spacer(),
                AnimatedBuilder(
                  animation: countA,
                  builder: (context, _) {
                    final n = (streak * countA.value).round();
                    return Transform.scale(
                      scale: 0.85 + 0.15 * countA.value,
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        '$n',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28 * s,
                          fontFamily: _pixel,
                          height: 1,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UsageCard extends StatelessWidget {
  final double s;
  final AccentTheme theme;
  final double percent;
  final Animation<double> intro;
  final Animation<double> loop;
  final Animation<double> countA;
  const _UsageCard({
    required this.s,
    required this.theme,
    required this.percent,
    required this.intro,
    required this.loop,
    required this.countA,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(22 * s),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(13 * s, 15 * s, 10 * s, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedBuilder(
                  animation: intro,
                  builder: (context, child) => Opacity(
                    opacity: _segValue(intro.value, 0.44, 0.66),
                    child: child,
                  ),
                  child: Text(
                    'использовано\nжидкости',
                    softWrap: false,
                    style: _label(s, 10),
                  ),
                ),
                SizedBox(height: 8 * s),
                AnimatedBuilder(
                  animation: countA,
                  builder: (context, _) {
                    final p = (percent * countA.value).round();
                    return Transform.scale(
                      scale: 0.85 + 0.15 * countA.value,
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        '$p%/100%',
                        softWrap: false,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11 * s,
                          fontFamily: _pixel,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const Spacer(),
          // "рожицы" идут от края до края карточки, как в макете
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _FaceChip(
                s: s,
                color: theme.chip,
                eyeHeight: 12,
                eyeTop: 8,
                intro: intro,
                loop: loop,
                phase: 0.00,
                order: 0,
              ),
              _FaceChip(
                s: s,
                color: theme.chip,
                eyeHeight: 6,
                eyeTop: 14,
                intro: intro,
                loop: loop,
                phase: 0.36,
                order: 1,
              ),
              _FaceChip(
                s: s,
                color: theme.chip,
                eyeHeight: 12,
                eyeTop: 12,
                intro: intro,
                loop: loop,
                phase: 0.68,
                order: 2,
              ),
            ],
          ),
          SizedBox(height: 4 * s),
        ],
      ),
    );
  }
}

class _FaceChip extends StatefulWidget {
  final double s;
  final Color color;
  final double eyeHeight;
  final double eyeTop;
  final Animation<double> intro;
  final Animation<double> loop;
  final double phase;
  final int order;
  const _FaceChip({
    required this.s,
    required this.color,
    required this.eyeHeight,
    required this.eyeTop,
    required this.intro,
    required this.loop,
    required this.phase,
    required this.order,
  });

  @override
  State<_FaceChip> createState() => _FaceChipState();
}

class _FaceChipState extends State<_FaceChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _tap;

  @override
  void initState() {
    super.initState();
    _tap = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  void _poke() => _tap.forward(from: 0);

  /// 1 = глаз открыт, ~0.15 = моргнул. Мигание занимает 6% цикла.
  static double _blink(double p, double width) {
    if (p >= width) return 1;
    final t = p / width;
    final k = t < 0.5 ? t * 2 : (1 - t) * 2;
    return 1 - 0.85 * k;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final begin = 0.52 + widget.order * 0.05;
    final end = begin + 0.24;

    Widget eye() => Container(
      width: 5 * s,
      height: widget.eyeHeight * s,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(3 * s),
      ),
    );

    return AnimatedBuilder(
      animation: Listenable.merge([widget.intro, widget.loop, _tap]),
      builder: (context, _) {
        final pop = _segValue(widget.intro.value, begin, end);
        final t = widget.loop.value * 2 * math.pi;

        // «дыхание» и покачивание
        final breath = math.sin(t + widget.order * 1.3);
        final bob = math.sin(t + widget.order * 1.1) * 1.2 * s;

        // глаза моргают и оглядываются по сторонам
        final blink = _blink(
          (widget.loop.value + widget.phase) % 1.0,
          widget.order == 1 ? 0.11 : 0.06,
        );
        final look = Offset(
          math.sin(t * 0.5 + widget.order * 1.7) * 1.2 * s,
          math.sin(t * 0.5 * 0.7 + widget.order) * 0.5 * s,
        );

        // реакция на тап: подпрыгивает и жмурится
        final hop = math.sin(_tap.value * math.pi);
        final wiggle = math.sin(_tap.value * math.pi * 2) * 0.05;

        final scale =
            (0.6 + 0.4 * Curves.easeOutBack.transform(pop)) * (1 + 0.12 * hop);

        return Opacity(
          opacity: pop,
          child: Transform.translate(
            offset: Offset(0, bob + (1 - pop) * 8 * s - 7 * s * hop),
            child: Transform.rotate(
              angle: wiggle,
              child: Transform.scale(
                scale: scale,
                child: Transform.scale(
                  scaleX: 1 + 0.02 * breath,
                  scaleY: 1 - 0.02 * breath,
                  alignment: Alignment.bottomCenter,
                  child: GestureDetector(
                    onTap: _poke,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: Container(
                        width: 33 * s,
                        height: 34 * s,
                        padding: EdgeInsets.only(top: widget.eyeTop * s),
                        decoration: BoxDecoration(
                          color: widget.color,
                          borderRadius: BorderRadius.circular(12 * s),
                        ),
                        child: Transform.translate(
                          offset: look,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Transform.scale(
                                scaleY: blink * (1 - 0.3 * hop),
                                alignment: Alignment.center,
                                child: eye(),
                              ),
                              SizedBox(width: 7 * s),
                              Transform.scale(
                                scaleY: blink * (1 - 0.3 * hop),
                                alignment: Alignment.center,
                                child: eye(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ReportButton extends StatelessWidget {
  final double s;
  final AccentTheme theme;
  final Animation<double> intro;
  final Animation<double> loop;
  final VoidCallback? onTap;
  const _ReportButton({
    required this.s,
    required this.theme,
    required this.intro,
    required this.loop,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(33.5 * s);

    return _Intro(
      animation: intro,
      dy: 0.22,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedBuilder(
            animation: loop,
            builder: (context, _) {
              // спокойное «дыхание» градиента: цвета плавно перетекают
              // между тёмным ядром и ярким краем, без бегущих полос
              final breath = 0.5 - 0.5 * math.cos(loop.value * 2 * math.pi);
              final drift = 0.18 * math.sin(loop.value * 2 * math.pi);
              final edge = Color.lerp(theme.edge, theme.core, 0.16 * breath)!;
              final core = Color.lerp(theme.core, theme.edge, 0.20 * breath)!;

              return Container(
                height: 67 * s,
                width: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment(-1 + drift, 0),
                    end: Alignment(1 + drift, 0),
                    colors: [edge, core, edge],
                    stops: const [0.05, 0.5, 0.95],
                  ),
                ),
                child: Text(
                  'получить отчет',
                  style: TextStyle(
                    color: theme.buttonText.withValues(alpha: 0.85),
                    fontSize: 15 * s,
                    letterSpacing: 0.5 * s,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
