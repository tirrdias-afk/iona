import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_settings.dart';
import 'cloud.dart'; // addIntake, currentUser
import 'intakes.dart';
import 'main.dart'; // personas, IodiAvatar, AssistantPage
import 'report_page.dart'; // ReportPage, AccentTheme
import 'settings_page.dart'; // SettingsPage, settingsAccent

// ───────────────────────── главный экран ─────────────────────────
//
// Все размеры сняты с референса попиксельно (кадр 252 × 707)
// и умножаются на s = ширина / 252.
// Три дашборда (iodi / vita / iron). Свайп листает их, тап по большому
// маскоту открывает страницу его ассистента.
//
// Градиенты собраны из слоёв: тёмная основа + светлые «пятна» по краям и
// углам, как на референсе. Пятна медленно дрейфуют и «дышат».

// Пиксельный шрифт для «0%» и «0».
const _pixelFont = 'PressStart2P';
const _monoFont = 'monospace';
const _monthNames = <String, List<String>>{
  'English': [
    'JANUARY',
    'FEBRUARY',
    'MARCH',
    'APRIL',
    'MAY',
    'JUNE',
    'JULY',
    'AUGUST',
    'SEPTEMBER',
    'OCTOBER',
    'NOVEMBER',
    'DECEMBER',
  ],
  'Русский': [
    'ЯНВАРЬ',
    'ФЕВРАЛЬ',
    'МАРТ',
    'АПРЕЛЬ',
    'МАЙ',
    'ИЮНЬ',
    'ИЮЛЬ',
    'АВГУСТ',
    'СЕНТЯБРЬ',
    'ОКТЯБРЬ',
    'НОЯБРЬ',
    'ДЕКАБРЬ',
  ],
  'Қазақша': [
    'ҚАҢТАР',
    'АҚПАН',
    'НАУРЫЗ',
    'СӘУІР',
    'МАМЫР',
    'МАУСЫМ',
    'ШІЛДЕ',
    'ТАМЫЗ',
    'ҚЫРКҮЙЕК',
    'ҚАЗАН',
    'ҚАРАША',
    'ЖЕЛТОҚСАН',
  ],
};

class _Tone {
  const _Tone(this.dark, this.mid, this.light, this.glow);
  final Color dark; // тёмная основа карточки «норма»
  final Color mid; // средний тон (левый край, верхние углы)
  final Color light; // светлая кромка снизу
  final Color glow; // свечение тёмных карточек и цифры
}

const _tones = [
  _Tone(
    Color(0xFF0A059E),
    Color(0xFF3D38DD),
    Color(0xFF6B67E5),
    Color(0xFF2406D0),
  ), // iodi
  _Tone(
    Color(0xFF52066E),
    Color(0xFFB04CD8),
    Color(0xFFD98CF0),
    Color(0xFFB510E0),
  ), // vita
  _Tone(
    Color(0xFF2F5C04),
    Color(0xFF7CC21A),
    Color(0xFFB4E85A),
    Color(0xFF86D412),
  ), // iron
];

const _cardBg = Color(0xFF141414);
const _innerBg = Color(0xFF242424);
const _barBg = Color(0xFF242424);
const _labelColor = Color(0xFFE6E6E6);

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.onLogout});

  /// Возврат на онбординг из раздела «account».
  final VoidCallback? onLogout;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _pages = PageController();
  int _i = 0;

  void _openAssistant(int index) {
    feedbackTap();
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        reverseTransitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (context, animation, secondaryAnimation) =>
            AssistantPage(initialIndex: index),
        transitionsBuilder: (context, anim, secondaryAnimation, child) {
          final curved = CurvedAnimation(parent: anim, curve: Curves.easeInOut);
          return FadeTransition(opacity: curved, child: child);
        },
      ),
    );
  }

  void _openSettings() {
    settingsAccent.value = personas[_i].color;
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) =>
            SettingsPage(onLogout: widget.onLogout),
        transitionsBuilder: (context, anim, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(opacity: curved, child: child);
        },
      ),
    );
  }

  void _openReport(int index) {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, 1);
    // первый день следующего месяца минус день = количество дней в месяце
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final startWeekday = first.weekday - 1; // 0 = ПН ... 6 = ВС
    const themes = [AccentTheme.blue, AccentTheme.purple, AccentTheme.green];

    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        reverseTransitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (context, animation, secondaryAnimation) => ReportPage(
          theme: themes[index % themes.length],
          month:
              (_monthNames[appLang.value] ??
              _monthNames['English']!)[now.month - 1],
          daysInMonth: daysInMonth,
          startWeekday: startWeekday,
          weekValues: currentWeek(personas[index].name),
          // вошёл через Google — реальные приёмы из базы, иначе демо-данные
          dayDoses: currentUser != null
              ? lastDays(personas[index].name, 30)
              : const [],
          streak: streakFor(personas[index].name),
          usedPercent: monthPercent(personas[index].name),
          onBack: () => Navigator.of(context).maybePop(),
          onReport: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Отчёт формируется…'),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          ),
        ),
        transitionsBuilder: (context, anim, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.05),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _next() {
    _pages.animateToPage(
      (_i + 1) % personas.length,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final w = math.min(mq.size.width, 480.0);
    final s = w / 252;
    final topPad = math.max(mq.padding.top, 8.0);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: w,
          child: Stack(
            children: [
              // мягкое фоновое свечение в цвете активного ассистента
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 600),
                  child: IgnorePointer(
                    key: ValueKey(_i),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0, -0.2),
                          radius: 1.0,
                          colors: [
                            _tones[_i].glow.withValues(alpha: 0.18),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              PageView.builder(
                controller: _pages,
                itemCount: personas.length,
                onPageChanged: (p) => setState(() => _i = p),
                itemBuilder: (context, p) => AnimatedBuilder(
                  animation: _pages,
                  builder: (context, child) {
                    var page = _i.toDouble();
                    if (_pages.hasClients && _pages.position.haveDimensions) {
                      page = _pages.page ?? page;
                    }
                    final d = (page - p).abs().clamp(0.0, 1.0);
                    return Opacity(
                      opacity: 1 - 0.3 * d,
                      child: Transform.scale(scale: 1 - 0.03 * d, child: child),
                    );
                  },
                  child: SingleChildScrollView(
                    padding: EdgeInsets.only(top: topPad),
                    child: SizedBox(
                      height: 707 * s,
                      child: _Dashboard(
                        persona: personas[p],
                        tone: _tones[p],
                        phase: p * 2.1,
                        s: s,
                        onMascot: () => _openAssistant(p),
                        onCalendar: () => _openReport(p),
                      ),
                    ),
                  ),
                ),
              ),
              // верхняя панель: вход в аккаунт/настройки слева
              Positioned(
                top: topPad + 14 * s,
                left: 15 * s,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _openSettings,
                  child: Container(
                    width: 29 * s,
                    height: 29 * s,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Icon(
                      Icons.person_outline_rounded,
                      size: 14 * s,
                      color: Colors.white70,
                    ),
                  ),
                ),
              ),
              // имя ассистента + индикаторы + переход
              Positioned(
                top: topPad + 14 * s,
                right: 15 * s,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // имя + точки: тап открывает страницу текущего ассистента
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openAssistant(_i),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            child: Text(
                              personas[_i].name,
                              key: ValueKey(_i),
                              style: TextStyle(
                                color: _labelColor.withValues(alpha: 0.8),
                                fontSize: 11 * s,
                                fontFamily: _monoFont,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                          SizedBox(width: 10 * s),
                          ...List.generate(personas.length, (i) {
                            final active = i == _i;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              margin: EdgeInsets.symmetric(horizontal: 2 * s),
                              width: active ? 14 * s : 5 * s,
                              height: 5 * s,
                              decoration: BoxDecoration(
                                color: active
                                    ? _tones[i].glow
                                    : Colors.white.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(3 * s),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    SizedBox(width: 10 * s),
                    GestureDetector(
                      onTap: _next,
                      child: Container(
                        width: 29 * s,
                        height: 29 * s,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 13 * s,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dashboard extends StatefulWidget {
  const _Dashboard({
    required this.persona,
    required this.tone,
    required this.phase,
    required this.s,
    required this.onMascot,
    required this.onCalendar,
  });

  final Persona persona;
  final _Tone tone;
  final double phase;
  final double s;
  final VoidCallback onMascot;
  final VoidCallback onCalendar;

  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<_Dashboard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat();

  double get s => widget.s;
  _Tone get tone => widget.tone;

  String get _name => widget.persona.name;
  double get _today => doseOn(_name, DateTime.now());

  void _onIntakes() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    intakes.addListener(_onIntakes);
  }

  // Тап по «норма на сегодня» отмечает приём (+25%), пока нет устройства.
  Future<void> _logIntake() async {
    final next = await addIntake(_name);
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$_name: ${(next * 100).round()}% нормы на сегодня'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  void dispose() {
    intakes.removeListener(_onIntakes);
    _c.dispose();
    super.dispose();
  }

  Widget _blob(Alignment center, double radius, Color c, double alpha) =>
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: radius,
            colors: [
              c.withValues(alpha: alpha),
              c.withValues(alpha: alpha * 0.45),
              c.withValues(alpha: 0),
            ],
            stops: const [0.0, 0.45, 1.0],
          ),
        ),
      );

  Widget _layers(List<Widget> Function(double t) build) => Positioned.fill(
    child: IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          fit: StackFit.expand,
          children: build(_c.value * 2 * math.pi + widget.phase),
        ),
      ),
    ),
  );

  Widget _card({
    required double left,
    required double top,
    required double w,
    required double h,
    required double radius,
    required List<Widget> children,
    Color color = _cardBg,
    VoidCallback? onTap,
  }) {
    Widget card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius * s),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 18 * s,
            offset: Offset(0, 8 * s),
          ),
        ],
      ),
      child: Stack(children: children),
    );

    if (onTap != null) {
      card = MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: card,
        ),
      );
    }

    return Positioned(
      left: left * s,
      top: top * s,
      width: w * s,
      height: h * s,
      child: card,
    );
  }

  @override
  Widget build(BuildContext context) {
    final persona = widget.persona;
    final c = persona.color;
    final d = persona.dark;
    final pi2 = 2 * math.pi;
    final week = currentWeek(persona.name);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // заголовок: центр по y ≈ 72
        Positioned(
          top: 63 * s,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Text(
                'IONA',
                style: TextStyle(
                  color: const Color(0xFFDADADA),
                  fontSize: 15 * s,
                  height: 1.2,
                  letterSpacing: 2.0,
                ),
              ),
            ),
          ),
        ),

        // ── «норма на сегодня»: x 5–247, y 109–273 ──
        _card(
          left: 5,
          top: 109,
          w: 242,
          h: 164,
          radius: 42,
          color: tone.dark,
          onTap: _logIntake,
          children: [
            _layers(
              (t) => [
                _blob(
                  Alignment(-1.3 + 0.05 * math.sin(t), 0.1 + 0.2 * math.cos(t)),
                  0.95,
                  tone.mid,
                  0.95,
                ),
                _blob(
                  Alignment(
                    -0.35 + 0.2 * math.sin(t),
                    1.45 + 0.05 * math.cos(t),
                  ),
                  1.0,
                  tone.light,
                  0.95,
                ),
                _blob(
                  Alignment(0.75 + 0.2 * math.cos(t + 1.3), 1.45),
                  0.95,
                  tone.light,
                  0.85,
                ),
                _blob(
                  Alignment(-1.15 + 0.08 * math.sin(t + 2.0), -1.25),
                  0.8,
                  tone.mid,
                  0.95,
                ),
                _blob(
                  Alignment(
                    1.15 + 0.08 * math.cos(t + 0.7),
                    -1.25 + 0.06 * math.sin(t),
                  ),
                  0.7,
                  tone.mid,
                  0.8,
                ),
              ],
            ),
            Positioned(
              left: 23 * s,
              top: 18 * s,
              child: Text(
                'норма на\nсегодня',
                style: TextStyle(
                  fontFamily: _monoFont,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontSize: 22 * s,
                  height: 1.32,
                ),
              ),
            ),
            Positioned(
              left: 15 * s,
              bottom: 14 * s,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 152 * s,
                    height: 29 * s,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(14.5 * s),
                    ),
                    alignment: Alignment.centerLeft,
                    padding: EdgeInsets.only(left: 10 * s),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                      width: math.max(4, 132 * _today) * s,
                      height: 14 * s,
                      decoration: BoxDecoration(
                        color: tone.dark.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(2 * s),
                      ),
                    ),
                  ),
                  SizedBox(width: 7 * s),
                  Text(
                    '${(_today * 100).round()}%',
                    style: TextStyle(
                      fontFamily: _pixelFont,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 20 * s,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        // ── «до идеального месяца»: x 7–245, y 300–422 ──
        _card(
          left: 7,
          top: 300,
          w: 238,
          h: 122,
          radius: 36,
          children: [
            _layers(
              (t) => [
                _blob(
                  Alignment(
                    -1.15 + 0.08 * math.sin(t),
                    -1.2 + 0.08 * math.cos(t),
                  ),
                  0.85 + 0.05 * math.sin(t + 1.0),
                  tone.glow,
                  0.95,
                ),
                _blob(
                  Alignment(
                    1.12 + 0.06 * math.cos(t + 2.0),
                    1.2 + 0.08 * math.sin(t + 2.0),
                  ),
                  0.6 + 0.05 * math.cos(t),
                  tone.glow,
                  0.9,
                ),
              ],
            ),
            Positioned(
              left: 26 * s,
              top: 43 * s,
              child: Text(
                'до идеального месяца',
                style: TextStyle(
                  color: _labelColor.withValues(alpha: 0.85),
                  fontSize: 12 * s,
                ),
              ),
            ),
            Positioned(
              left: 16 * s,
              top: 61 * s,
              width: 150 * s,
              height: 48 * s,
              child: Container(
                decoration: BoxDecoration(
                  color: _innerBg.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(17 * s),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.04),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 177 * s,
              top: 83 * s,
              child: Text(
                '${monthPercent(_name).round()}%',
                style: TextStyle(
                  fontFamily: _pixelFont,
                  fontWeight: FontWeight.bold,
                  color: tone.glow,
                  fontSize: 21 * s,
                ),
              ),
            ),
          ],
        ),

        // ── «серия»: x 13–115, y 440–541 ──
        _card(
          left: 13,
          top: 440,
          w: 102,
          h: 101,
          radius: 33,
          children: [
            _layers(
              (t) => [
                _blob(
                  Alignment(
                    0.85 + 0.15 * math.sin(t),
                    0.95 + 0.1 * math.cos(t),
                  ),
                  1.0,
                  tone.glow,
                  0.95,
                ),
                _blob(
                  Alignment(
                    1.0 + 0.1 * math.cos(t + 1.0),
                    1.0 + 0.06 * math.sin(t + 1.0),
                  ),
                  0.5,
                  tone.glow,
                  0.7,
                ),
              ],
            ),
            Positioned(
              left: 16 * s,
              top: 16 * s,
              child: Text(
                'СЕРИЯ',
                style: TextStyle(
                  color: _labelColor.withValues(alpha: 0.85),
                  fontSize: 10 * s,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            Positioned(
              left: 16 * s,
              bottom: 13 * s,
              child: Text(
                '${streakFor(_name)}',
                style: TextStyle(
                  fontFamily: _pixelFont,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontSize: 30 * s,
                  height: 1.0,
                ),
              ),
            ),
          ],
        ),

        // ── большой маскот: x 137–238, y 440–541 — тап открывает ассистента ──
        // Зона нажатия чуть больше самого маскота (118 вместо 108), чтобы
        // попадать по нему было легко даже краем пальца/курсора.
        Positioned(
          left: 132 * s,
          top: 435 * s,
          child: Semantics(
            button: true,
            label: 'Открыть ${persona.name}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onMascot,
              child: SizedBox(
                width: 118 * s,
                height: 118 * s,
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    // ореол вокруг маскота
                    AnimatedBuilder(
                      animation: _c,
                      builder: (context, _) => Container(
                        width: 108 * s,
                        height: 108 * s,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: tone.glow.withValues(
                                alpha: 0.18 + 0.08 * math.sin(_c.value * pi2),
                              ),
                              blurRadius: 30 * s,
                            ),
                          ],
                        ),
                      ),
                    ),
                    IodiAvatar(
                      color: c,
                      dark: d,
                      temper: persona.temper,
                      size: 101 * s,
                      onTap: widget.onMascot,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // ── неделя: x 8–244, y 558–684 ──
        _card(
          left: 8,
          top: 558,
          w: 236,
          h: 126,
          radius: 32,
          onTap: widget.onCalendar,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(18 * s, 12 * s, 18 * s, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final (i, day) in const [
                    'ПН',
                    'ВТ',
                    'СР',
                    'ЧТ',
                    'ПТ',
                    'СБ',
                    'ВС',
                  ].indexed)
                    Column(
                      children: [
                        Container(
                          width: 21 * s,
                          height: 68 * s,
                          clipBehavior: Clip.antiAlias,
                          alignment: Alignment.bottomCenter,
                          decoration: BoxDecoration(
                            color: _barBg,
                            borderRadius: BorderRadius.circular(7 * s),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.03),
                            ),
                          ),
                          // заполнение — доля нормы за этот день недели
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeOutCubic,
                            width: double.infinity,
                            height: 68 * s * week[i],
                            color: tone.glow.withValues(alpha: 0.85),
                          ),
                        ),
                        SizedBox(height: 4 * s),
                        Text(
                          day,
                          style: TextStyle(
                            color: _labelColor.withValues(alpha: 0.75),
                            fontSize: 11 * s,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),

        // ── маленькие маскоты-«гости» ──
        Positioned(
          left: -4 * s,
          top: 21 * s,
          child: IgnorePointer(
            child: Transform.rotate(
              angle: -0.35,
              child: IodiAvatar(
                color: c,
                dark: d,
                temper: persona.temper,
                size: 38 * s,
              ),
            ),
          ),
        ),
        Positioned(
          left: 152 * s,
          top: 60 * s,
          child: IgnorePointer(
            child: SizedBox(
              width: 80 * s,
              height: 80 * s,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  AnimatedBuilder(
                    animation: _c,
                    builder: (context, _) => Opacity(
                      opacity:
                          0.75 + 0.25 * math.sin(_c.value * pi2 + widget.phase),
                      child: SizedBox(
                        width: 80 * s,
                        height: 80 * s,
                        child: _blob(Alignment.center, 0.5, tone.light, 0.6),
                      ),
                    ),
                  ),
                  Transform.rotate(
                    angle: 0.25,
                    child: IodiAvatar(
                      color: c,
                      dark: d,
                      temper: persona.temper,
                      size: 38 * s,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
