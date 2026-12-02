import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'ai_client.dart';
import 'app_settings.dart';
import 'chat_history.dart';
import 'cloud.dart';
import 'firebase_options.dart';
import 'home_page.dart';
import 'onboarding/iona_onboarding.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _initFirebase();
  await initAppSettings();
  // уже вошёл раньше — подтягиваем профиль из облака
  if (currentUser != null) unawaited(onSignedIn());
  runApp(const IodiApp());
}

/// Ключ Fraud Defense (reCAPTCHA Enterprise) для App Check на вебе (он публичный, не секрет).
/// Передаётся при сборке: --dart-define=RECAPTCHA_SITE_KEY=...
const _recaptchaSiteKey = String.fromEnvironment(
  'RECAPTCHA_SITE_KEY',
  defaultValue: '6LdTOjwuAAAAAMEch_-pr3UTQTRxXcYKRrAs3t1_',
);

/// Запускает Firebase и App Check. Если что-то не так — приложение всё равно
/// работает, просто ассистенты отвечают офлайн-фразами.
Future<void> _initFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
    // ждём, пока Firebase восстановит прошлый вход (на вебе это асинхронно)
    await FirebaseAuth.instance.authStateChanges().first.timeout(
      const Duration(seconds: 5),
      onTimeout: () => null,
    );
    final WebProvider? web = !kIsWeb
        ? null
        : _recaptchaSiteKey.isNotEmpty
        ? ReCaptchaEnterpriseProvider(_recaptchaSiteKey)
        : kDebugMode
        ? WebDebugProvider() // токен появится в консоли браузера
        : null;
    if (kIsWeb && web == null) {
      debugPrint('RECAPTCHA_SITE_KEY not set — AI assistants are offline');
      return;
    }
    await FirebaseAppCheck.instance.activate(
      providerWeb: web,
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
    );
    aiEnabled = true;
  } catch (e) {
    debugPrint('Firebase init failed, AI assistants are offline: $e');
  }
}

class IodiApp extends StatelessWidget {
  const IodiApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    scaffoldMessengerKey: appMessengerKey,
    title: 'iodi',
    scrollBehavior: const _MouseScrollBehavior(),
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.black,
    ),
    home: const _AppRoot(),
  );
}

/// Сначала онбординг IONA, после подключения устройства — главный экран.
class _AppRoot extends StatefulWidget {
  const _AppRoot();

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> {
  // кто уже вошёл через Google, сразу попадает на главный экран
  bool _onboarded = currentUser != null;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 900),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: _onboarded
          ? HomePage(
              key: const ValueKey('home'),
              onLogout: () {
                unawaited(signOut());
                if (mounted) setState(() => _onboarded = false);
              },
            )
          : IonaOnboarding(
              key: const ValueKey('onboarding'),
              onGoogleSignIn: firebaseReady ? signInWithGoogle : null,
              onFinished: () {
                if (mounted) setState(() => _onboarded = true);
              },
            ),
    );
  }
}

// На вебе Flutter по умолчанию не листает мышью — добавляем мышь в dragDevices.
class _MouseScrollBehavior extends MaterialScrollBehavior {
  const _MouseScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
  };
}

// ───────────────────────── данные ─────────────────────────

enum Temper { cheerful, sleepy, serious }

class Persona {
  const Persona(this.name, this.color, this.dark, this.temper, this.greeting);
  final String name;
  final Color color; // яркий цвет краёв и углов
  final Color dark; // тёмный цвет центра
  final Temper temper;
  final String greeting;
}

const personas = [
  Persona(
    'iodi',
    Color(0xFF19A7F5),
    Color(0xFF04558F),
    Temper.cheerful,
    "Hi, I'm your virtual assistant.",
  ),
  Persona(
    'vita',
    Color(0xFFCB1DF0),
    Color(0xFF7A0096),
    Temper.sleepy,
    "Hi… I'm your virtual assistant… 🥱",
  ),
  Persona(
    'iron',
    Color(0xFF8FE81A),
    Color(0xFF468F00),
    Temper.serious,
    "Hello. I'm your virtual assistant.",
  ),
];

// Стартовая страница бесконечной карусели (кратна 3, значит это iodi).
const _loopBase = 3000;

// Направление карусели. true: свайп влево → iron, свайп вправо → vita
// (iron справа от iodi, vita слева). false: наоборот, как на макете.
const _reverseSwipe = true;

class Msg {
  const Msg(this.text, this.fromUser);
  final String text;
  final bool fromUser;
}

// ───────────────────────── страница ─────────────────────────
//
// Все размеры взяты с референса (кадр 317 × 677) и умножаются на s = ширина / 317.

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key, this.initialIndex = 0});

  /// Какого ассистента открыть: 0 — iodi, 1 — vita, 2 — iron.
  final int initialIndex;

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage>
    with SingleTickerProviderStateMixin {
  // Бесконечная карусель по кругу: iodi → vita → iron → iodi …
  // Страница p показывает ассистента p % 3; стартуем с середины, чтобы
  // можно было листать в обе стороны без конца.
  late final _pages = PageController(
    viewportFraction: 229 / 317,
    initialPage: _loopBase + widget.initialIndex,
  );
  // по ключу на каждую страницу, чтобы не было дублей при зацикливании
  final _keys = <int, GlobalKey<IodiAvatarState>>{};
  GlobalKey<IodiAvatarState> _keyFor(int p) =>
      _keys.putIfAbsent(p, () => GlobalKey<IodiAvatarState>());
  final _scroll = ScrollController();
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _rnd = math.Random();

  // анимация входа на страницу: панель, ассистент и кнопки появляются
  // не одновременно, а с небольшой задержкой друг за другом
  late final AnimationController _intro;
  late final CurvedAnimation _fadeIn;
  late final CurvedAnimation _panelIn;
  late final CurvedAnimation _avatarIn;
  late final CurvedAnimation _chromeIn;

  // у каждого ассистента свой чат
  late final _history = ChatHistory<Msg>({
    for (final p in personas)
      p.name: <Msg>[if (botMsgs.value) Msg(p.greeting, false)],
  });
  List<Msg> get _msgs => _history.of(personas[_index].name);

  late int _page = _loopBase + widget.initialIndex;
  int get _index => _page % personas.length;
  int? _thinkingIn;
  bool _busy = false;

  // у каждого ассистента сохраняется недописанное сообщение
  final _drafts = List<String>.filled(personas.length, '');

  void _restoreDraft(int i) {
    final text = _drafts[i];
    _input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  IodiAvatarState? get _avatar => _keyFor(_page).currentState;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeIn = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
    );
    _panelIn = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.0, 0.9, curve: Curves.easeOutCubic),
    );
    _avatarIn = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.08, 1.0, curve: Curves.easeOutBack),
    );
    _chromeIn = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
    );
    _intro.forward();
    _input.addListener(_onType);
    _focus.addListener(_onFocus);
    unawaited(_loadSavedChats());
  }

  // Подтягиваем сохранённые чаты из Firestore (если пользователь вошёл).
  Future<void> _loadSavedChats() async {
    for (final p in personas) {
      final saved = await loadChat(p.name);
      if (!mounted) return;
      if (saved.isEmpty) continue;
      setState(() {
        final list = _history.of(p.name);
        final greeting = botMsgs.value ? 1 : 0;
        final fresh = list.skip(greeting).toList();
        list
          ..removeRange(greeting, list.length)
          ..addAll([for (final m in saved) Msg(m.text, m.fromUser)])
          ..addAll(fresh);
      });
    }
    _scrollDown();
  }

  @override
  void dispose() {
    _input.removeListener(_onType);
    _focus.removeListener(_onFocus);
    _pages.dispose();
    _scroll.dispose();
    _input.dispose();
    _focus.dispose();
    _fadeIn.dispose();
    _panelIn.dispose();
    _avatarIn.dispose();
    _chromeIn.dispose();
    _intro.dispose();
    super.dispose();
  }

  void _onType() {
    if (!_focus.hasFocus) return;
    final dx = ((_input.text.length % 12) / 11 - 0.5) * 1.3;
    _avatar?.lookAt(Offset(dx, 0.9), hold: true);
  }

  void _onFocus() {
    _avatar?.lookAt(
      _focus.hasFocus ? const Offset(0, 0.9) : Offset.zero,
      hold: true,
    );
  }

  // Глаза следят за пальцем по всему экрану.
  void _track(PointerEvent e) {
    if (_focus.hasFocus) return;
    final key = _keyFor(_page);
    final st = key.currentState;
    final ro = key.currentContext?.findRenderObject();
    if (st == null || ro is! RenderBox || !ro.attached || !ro.hasSize) return;
    final center = ro.localToGlobal(ro.size.center(Offset.zero));
    final d = (e.position - center) / 180;
    st.lookAt(d.distance > 1 ? d / d.distance : d);
  }

  void _addMsg(int i, Msg m) {
    setState(() => _history.add(personas[i].name, m));
    saveChatMessage(personas[i].name, m.text, fromUser: m.fromUser);
    if (i == _index) _scrollDown();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    final i = _index;
    final t = personas[i].temper;
    final av = _avatar;

    hapticImpact();
    _input.clear();
    _drafts[i] = '';
    _addMsg(i, Msg(text, true));
    if (!botMsgs.value) {
      appMessengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text('Messages from assistants are off'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _thinkingIn = i;
    });
    _scrollDown();
    av?.react(
      Mood.thinking,
      move: Move.none,
      hold: const Duration(seconds: 30),
    );

    final base = switch (t) {
      Temper.cheerful => 1000,
      Temper.sleepy => 1800, // долго раскачивается
      Temper.serious => 600, // отвечает быстро
    };
    final delay = Future.delayed(
      Duration(milliseconds: base + _rnd.nextInt(700)),
    );
    var (reply, mood) = _replyFor(t, text);
    if (aiEnabled) {
      try {
        final turns = [
          for (final m in _history.of(personas[i].name))
            AiTurn(m.text, fromUser: m.fromUser),
        ];
        reply = await askPersona(personas[i].name, turns);
        mood = _moodFor(t, reply);
      } catch (e) {
        debugPrint('Gemini error, using offline reply: $e');
      }
    }
    await delay;
    if (!mounted) return;

    setState(() => _thinkingIn = null);
    _addMsg(i, Msg(reply, false));
    final move = t == Temper.serious
        ? Move.none
        : (mood == Mood.surprised ? Move.jump : Move.wiggle);
    av?.react(mood, move: move, hold: const Duration(milliseconds: 2400));
    if (prefSound.value) {
      av?.setTalking(true);
      await Future.delayed(
        Duration(milliseconds: (reply.length * 55).clamp(900, 3200).toInt()),
      );
      av?.setTalking(false);
    }
    if (mounted) setState(() => _busy = false);
  }

  // Настроение аватара для ответа от ИИ — по характеру и содержанию.
  Mood _moodFor(Temper t, String reply) {
    final s = reply.toLowerCase();
    switch (t) {
      case Temper.cheerful:
        if (reply.contains('!') && reply.contains('?')) return Mood.surprised;
        return _rnd.nextBool() ? Mood.happy : Mood.wink;
      case Temper.sleepy:
        return s.contains('zz') || s.contains('💤') || s.contains('🥱')
            ? Mood.sleepy
            : Mood.idle;
      case Temper.serious:
        return Mood.idle;
    }
  }

  // Офлайн-ответы: используются, если ключ Gemini не задан или сеть недоступна.
  (String, Mood) _replyFor(Temper t, String raw) {
    final s = raw.toLowerCase();
    T pick<T>(List<T> l) => l[_rnd.nextInt(l.length)];

    final greet =
        RegExp(r'\b(hi|hello|hey)\b').hasMatch(s) || s.contains('привет');
    final thanks =
        s.contains('love') || s.contains('thank') || s.contains('спасибо');
    final joke = s.contains('joke') || s.contains('шутк');
    final sleep =
        s.contains('sleep') || s.contains('tired') || s.contains('спать');
    final question = s.contains('?');

    switch (t) {
      case Temper.cheerful:
        if (greet) return ('Hey hey! So good to see you 👋', Mood.happy);
        if (thanks) {
          return ("Aww, stop it, you're making me blush 💙", Mood.happy);
        }
        if (joke) {
          return (
            'Why do programmers prefer dark mode? Because light attracts bugs 🐛',
            Mood.happy,
          );
        }
        if (sleep) {
          return ('Shhh… maybe a little nap for both of us 😴', Mood.sleepy);
        }
        if (question) {
          return (
            pick([
              "Hmm, good question! I'd say… yes 😄",
              'Let me think… my circuits say maybe 🤔',
              'Ooh, I like where this is going!',
            ]),
            Mood.wink,
          );
        }
        return (
          pick([
            'Tell me more, I am all eyes 👀',
            'Interesting! Go on…',
            "That's pretty cool, honestly ✨",
            'Noted! I will pretend I understood everything 😎',
          ]),
          pick([Mood.happy, Mood.surprised, Mood.wink]),
        );

      case Temper.sleepy:
        if (greet) return ('Hmm? Oh… hi… 🥱', Mood.idle);
        if (thanks) return ('Mmm… you are welcome… 💜', Mood.happy);
        if (joke) {
          return ('A joke… I dozed off halfway through it 😴', Mood.sleepy);
        }
        if (sleep) return ('Yes… sleep… great idea… zzz', Mood.sleepy);
        if (question) {
          return (
            pick([
              'Mmm… ask me again after a nap…',
              'Maybe… I was not really listening… 🥱',
              'Yes… probably… I think…',
            ]),
            Mood.idle,
          );
        }
        return (
          pick([
            'Mhm… go on… I am listening… kind of…',
            'Sorry, what? …just kidding. Maybe.',
            'So cozy here… 💤',
          ]),
          pick([Mood.idle, Mood.sleepy]),
        );

      case Temper.serious:
        if (greet) return ('Hello. State your request.', Mood.idle);
        if (thanks) return ('Acknowledged.', Mood.idle);
        if (joke) return ('I do not joke. Ask me something useful.', Mood.idle);
        if (sleep) return ('Rest is productive. Proceed.', Mood.idle);
        if (question) {
          return (
            pick([
              'Short answer: it depends. I need more data.',
              'Affirmative.',
              'Negative. Reconsider.',
            ]),
            Mood.idle,
          );
        }
        return (
          pick(['Understood.', 'Noted. Continue.', 'Be specific, please.']),
          Mood.idle,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final w = math.min(mq.size.width, 480.0);
    final h = mq.size.height;
    final s = w / 317;
    // когда открыта клавиатура, поднимаем весь экран так, чтобы поле ввода осталось видно
    final shift = math.min(0.0, 50 * s - mq.viewInsets.bottom);
    final accent = personas[_index].color;

    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: false,
      body: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _track,
        onPointerMove: _track,
        onPointerHover: _track,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: w,
              height: h,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: shift),
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                builder: (context, dy, _) => Transform.translate(
                  offset: Offset(0, dy),
                  child: _layout(s, accent),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layout(double s, Color accent) {
    const jumpRoom = 40.0; // запас сверху и снизу под прыжки и растяжение
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // панель: x 36–279, верх 250
        Positioned(
          left: 36 * s,
          right: 38 * s,
          top: 250 * s,
          bottom: 58 * s,
          child: FadeTransition(
            opacity: _fadeIn,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.06),
                end: Offset.zero,
              ).animate(_panelIn),
              child: _panel(s, accent),
            ),
          ),
        ),
        // мягкое свечение вокруг текущего ассистента
        Positioned(
          top: (122 - jumpRoom) * s,
          left: 0,
          right: 0,
          height: (229 + jumpRoom * 2) * s,
          child: FadeTransition(
            opacity: _fadeIn,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.7, end: 1).animate(_avatarIn),
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    width: 300 * s,
                    height: 300 * s,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          accent.withValues(alpha: 0.20),
                          accent.withValues(alpha: 0.06),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // заголовок: центр по y = 115
        Positioned(
          top: 103 * s,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: FadeTransition(
              opacity: _chromeIn,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, -0.35),
                  end: Offset.zero,
                ).animate(_chromeIn),
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(
                      personas[_index].name,
                      key: ValueKey(_index),
                      style: TextStyle(
                        color: const Color(0xFFDADADA),
                        fontSize: 19 * s,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // карусель: ассистент 229 × 229, верх по y = 133
        Positioned(
          top: (133 - jumpRoom) * s,
          left: 0,
          right: 0,
          height: (229 + jumpRoom * 2) * s,
          child: FadeTransition(
            opacity: _fadeIn,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.86, end: 1).animate(_avatarIn),
              child: PageView.builder(
                controller: _pages,
                reverse: _reverseSwipe,
                clipBehavior: Clip.none,
                // itemCount не задан: страницы бесконечны в обе стороны
                onPageChanged: (p) {
                  _drafts[_index] = _input.text;
                  final next = p % personas.length;
                  setState(() => _page = p);
                  _restoreDraft(next);
                  _keyFor(p).currentState?.greet();
                  _scrollDown();
                },
                itemBuilder: (context, p) {
                  final persona = personas[p % personas.length];
                  return AnimatedBuilder(
                    animation: _pages,
                    builder: (context, child) {
                      var page = _page.toDouble();
                      if (_pages.hasClients && _pages.position.haveDimensions) {
                        page = _pages.page ?? page;
                      }
                      final d = (page - p).abs().clamp(0.0, 1.0);
                      // соседние ассистенты меньше и только выглядывают по краям
                      return Transform.scale(scale: 1 - 0.18 * d, child: child);
                    },
                    child: Center(
                      child: IodiAvatar(
                        key: _keyFor(p),
                        color: persona.color,
                        dark: persona.dark,
                        temper: persona.temper,
                        size: 229 * s,
                        onTap: () {
                          feedbackTap();
                          if (p == _page) {
                            // тап по текущему ассистенту — назад на главный экран
                            Navigator.of(context).maybePop();
                          } else {
                            _pages.animateToPage(
                              p,
                              duration: const Duration(milliseconds: 450),
                              curve: Curves.easeOutCubic,
                            );
                          }
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        // серый кружок: x 255–293, y 33–71 — следующий ассистент
        Positioned(
          top: 33 * s,
          right: 24 * s,
          child: FadeTransition(
            opacity: _chromeIn,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.35, 0),
                end: Offset.zero,
              ).animate(_chromeIn),
              child: _CircleButton(
                size: 38 * s,
                color: const Color(0xFFD9D9D9),
                onTap: () => _pages.animateToPage(
                  _page + 1,
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                ),
                child: Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16 * s,
                  color: const Color(0xFF1F1F1F),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _panel(double s, Color accent) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF252525), Color(0xFF161616)],
        ),
        borderRadius: BorderRadius.circular(28 * s),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 30 * s,
            offset: Offset(0, 10 * s),
          ),
        ],
      ),
      // сообщения плавно уходят под аватара, а не обрезаются резко
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28 * s),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF252525), Color(0x00252525)],
          stops: [0.02, 0.30],
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              // первый пузырь начинается на 137 ниже верха панели
              padding: EdgeInsets.fromLTRB(16 * s, 137 * s, 16 * s, 8 * s),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final m in _msgs) _Bubble(m, accent, s),
                  if (_thinkingIn == _index) _TypingDots(s, accent),
                ],
              ),
            ),
          ),
          // поле ввода: 212 × 45, снизу отступ 13
          Padding(
            padding: EdgeInsets.fromLTRB(16 * s, 0, 15 * s, 13 * s),
            child: AnimatedBuilder(
              animation: _focus,
              builder: (context, _) {
                final focused = _focus.hasFocus;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 45 * s,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1B1B1B), Color(0xFF111111)],
                    ),
                    borderRadius: BorderRadius.circular(16 * s),
                    border: Border.all(
                      color: focused
                          ? accent.withValues(alpha: 0.55)
                          : Colors.white.withValues(alpha: 0.07),
                    ),
                    boxShadow: focused
                        ? [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.18),
                              blurRadius: 14 * s,
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(left: 16 * s),
                          child: TextField(
                            controller: _input,
                            focusNode: _focus,
                            cursorColor: accent,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            style: TextStyle(
                              color: const Color(0xFFEEEEEE),
                              fontSize: 14 * s,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              hintText: 'Type a message…',
                              hintStyle: TextStyle(
                                color: const Color(0xFF6B6B6B),
                                fontSize: 14 * s,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.only(right: 6 * s),
                        child: SizedBox(
                          width: 36 * s,
                          child: ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _input,
                            builder: (context, v, _) {
                              final has = v.text.trim().isNotEmpty;
                              // пока идёт ответ, отправка заблокирована
                              final typing = _thinkingIn == _index;
                              final busy = typing || _busy;
                              final active = has && !busy;
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: active ? _send : null,
                                child: Center(
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutBack,
                                    width: (busy || has ? 34 : 30) * s,
                                    height: (busy || has ? 34 : 30) * s,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: active
                                          ? accent
                                          : Colors.white.withValues(
                                              alpha: 0.05,
                                            ),
                                      boxShadow: active
                                          ? [
                                              BoxShadow(
                                                color: accent.withValues(
                                                  alpha: 0.45,
                                                ),
                                                blurRadius: 12 * s,
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: typing
                                        ? SizedBox(
                                            width: 15 * s,
                                            height: 15 * s,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2 * s,
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                    accent.withValues(
                                                      alpha: 0.9,
                                                    ),
                                                  ),
                                            ),
                                          )
                                        : Icon(
                                            Icons.play_arrow_rounded,
                                            size: 22 * s,
                                            color: has
                                                ? Colors.black87
                                                : const Color(0xFF6A6A6A),
                                          ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// Круглая кнопка с мягкой реакцией на наведение и нажатие.
class _CircleButton extends StatefulWidget {
  const _CircleButton({
    required this.size,
    required this.color,
    required this.onTap,
    required this.child,
  });

  final double size;
  final Color color;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_CircleButton> createState() => _CircleButtonState();
}

class _CircleButtonState extends State<_CircleButton> {
  bool _down = false;
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.88 : (_hover ? 1.06 : 1.0),
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: s,
            height: s,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: _down ? 0.12 : 0.28),
                  blurRadius: s * (_down ? 0.15 : 0.35),
                  offset: Offset(0, s * (_down ? 0.03 : 0.10)),
                ),
              ],
            ),
            child: AnimatedSlide(
              offset: _down ? const Offset(0.10, 0) : Offset.zero,
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOut,
              child: Center(child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── сообщения ─────────────────────────

class _Bubble extends StatelessWidget {
  const _Bubble(this.msg, this.accent, this.s);
  final Msg msg;
  final Color accent;
  final double s;

  @override
  Widget build(BuildContext context) {
    final me = msg.fromUser;
    return Padding(
      padding: EdgeInsets.only(bottom: 8 * s),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (context, v, child) => Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.5 + 0.5 * v,
            alignment: me ? Alignment.bottomRight : Alignment.bottomLeft,
            child: child,
          ),
        ),
        child: Align(
          alignment: me ? Alignment.centerRight : Alignment.centerLeft,
          child: LayoutBuilder(
            builder: (context, box) => ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.78),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 15 * s,
                  vertical: 8 * s,
                ),
                decoration: BoxDecoration(
                  gradient: me
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.lerp(accent, Colors.black, 0.22)!,
                            Color.lerp(accent, Colors.black, 0.52)!,
                          ],
                        )
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF373737), Color(0xFF262626)],
                        ),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(20 * s),
                    topRight: Radius.circular(20 * s),
                    bottomLeft: Radius.circular(me ? 20 * s : 7 * s),
                    bottomRight: Radius.circular(me ? 7 * s : 20 * s),
                  ),
                  border: Border.all(
                    color: me
                        ? accent.withValues(alpha: 0.35)
                        : Colors.white.withValues(alpha: 0.07),
                  ),
                  boxShadow: me
                      ? [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.22),
                            blurRadius: 14 * s,
                            offset: Offset(0, 4 * s),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  msg.text,
                  style: TextStyle(
                    color: const Color(0xFFF2F2F2),
                    fontSize: 14 * s,
                    height: 1.25,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots(this.s, this.accent);
  final double s;
  final Color accent;

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final accent = widget.accent;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 15 * s, vertical: 14 * s),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF373737), Color(0xFF262626)],
          ),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20 * s),
            topRight: Radius.circular(20 * s),
            bottomLeft: Radius.circular(7 * s),
            bottomRight: Radius.circular(20 * s),
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              final y =
                  -math.max(
                    0.0,
                    math.sin(2 * math.pi * (_c.value - i * 0.15)),
                  ) *
                  5 *
                  s;
              return Transform.translate(
                offset: Offset(0, y),
                child: Container(
                  width: 7 * s,
                  height: 7 * s,
                  margin: EdgeInsets.symmetric(horizontal: 2.5 * s),
                  decoration: BoxDecoration(
                    color: Color.lerp(accent, Colors.white, 0.45),
                    shape: BoxShape.circle,
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── ассистент ─────────────────────────
//
// «Желе»: тянешь пальцем — тянется за ним и смотрит на палец, отпускаешь —
// пружинит назад. Характер (Temper) меняет живость, глаза, дыхание и сон.

enum Mood { idle, happy, surprised, wink, thinking, sleepy }

enum Move { none, jump, wiggle }

class IodiAvatar extends StatefulWidget {
  const IodiAvatar({
    super.key,
    required this.color,
    required this.dark,
    required this.temper,
    required this.size,
    this.onTap,
  });

  final Color color;
  final Color dark;
  final Temper temper;
  final double size;
  final VoidCallback? onTap;

  @override
  State<IodiAvatar> createState() => IodiAvatarState();
}

class IodiAvatarState extends State<IodiAvatar> with TickerProviderStateMixin {
  final _rnd = math.Random();

  late final AnimationController _breath;
  late final AnimationController _tick;
  late final AnimationController _blink;
  late final AnimationController _react;
  late final AnimationController _talk;
  late final AnimationController _spring;
  late final AnimationController _doze; // 0 — бодрствует, 1 — уснул
  late final AnimationController _zs; // полёт «z z z»

  Timer? _blinkT, _moodT, _lookT, _sleepT, _glanceT;

  Mood _mood = Mood.idle;
  Move _move = Move.none;
  Offset _look = Offset.zero;
  Offset _glance = Offset.zero;
  bool _talking = false;

  Offset _pull = Offset.zero;
  Offset _releasePull = Offset.zero;
  bool _held = false;

  Temper get _t => widget.temper;

  // «живость» движений: сквош, прыжок, покачивание
  double get _lively => switch (_t) {
    Temper.cheerful => 1.0,
    Temper.sleepy => 0.55,
    Temper.serious => 0.3,
  };

  // во сколько раз реже и слабее глаза косятся
  double get _glanceK => switch (_t) {
    Temper.cheerful => 1.0,
    Temper.sleepy => 2.0,
    Temper.serious => 2.2,
  };

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: switch (_t) {
          Temper.cheerful => 3200,
          Temper.sleepy => 5200,
          Temper.serious => 3800,
        },
      ),
    )..repeat(reverse: true);
    _tick = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _blink = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _t == Temper.sleepy ? 340 : 130),
    );
    _react = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
      value: 1,
    );
    _talk = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _spring = AnimationController.unbounded(vsync: this);
    _doze = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _zs = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
    _scheduleBlink();
    _scheduleGlance();
    _armSleep();
  }

  @override
  void dispose() {
    _blinkT?.cancel();
    _moodT?.cancel();
    _lookT?.cancel();
    _sleepT?.cancel();
    _glanceT?.cancel();
    _breath.dispose();
    _tick.dispose();
    _blink.dispose();
    _react.dispose();
    _talk.dispose();
    _spring.dispose();
    _doze.dispose();
    _zs.dispose();
    super.dispose();
  }

  // ── публичное API ──

  /// Смотреть в сторону. [n] — вектор от -1 до 1. Если [hold] = false, через
  /// 0,9 секунды глаза вернутся в центр.
  void lookAt(Offset n, {bool hold = false}) {
    if (!mounted) return;
    if (_mood == Mood.sleepy) {
      if (!hold) return;
      _sleepT?.cancel();
      _wakeUp();
    }
    _lookT?.cancel();
    setState(() => _look = n);
    if (!hold) {
      _lookT = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _look = Offset.zero);
      });
    }
    _armSleep();
  }

  /// Эмоция + движение тела на время [hold].
  void react(
    Mood mood, {
    Move move = Move.jump,
    Duration hold = const Duration(milliseconds: 1600),
  }) {
    if (!mounted) return;
    _sleepT?.cancel();
    _moodT?.cancel();
    setState(() {
      _mood = mood;
      _move = move;
    });
    if (mood == Mood.sleepy) {
      _doze.forward();
    } else {
      _doze.animateBack(
        0,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOut,
      );
    }
    if (move == Move.none) {
      _react.value = 1;
    } else {
      _react.forward(from: 0);
    }
    _moodT = Timer(hold, () {
      if (!mounted) return;
      setState(() => _mood = Mood.idle);
      _wakeUp();
      _armSleep();
    });
  }

  /// Плавно разбудить: веки поднимаются, «z z z» растворяются.
  void _wakeUp([Mood mood = Mood.idle]) {
    _doze.animateBack(
      0,
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOut,
    );
    if (_mood == Mood.sleepy) setState(() => _mood = mood);
  }

  void setTalking(bool v) {
    if (!mounted) return;
    _talking = v;
    if (v) {
      _talk.repeat(reverse: true);
    } else {
      _talk
        ..stop()
        ..value = 0;
    }
  }

  /// Реакция при листании на этого ассистента.
  void greet() {
    switch (_t) {
      case Temper.cheerful:
        react(Mood.happy, hold: const Duration(milliseconds: 900));
      case Temper.sleepy:
        react(
          Mood.surprised,
          move: Move.none,
          hold: const Duration(milliseconds: 700),
        );
      case Temper.serious:
        lookAt(const Offset(0.7, 0)); // коротко оглядывается и возвращается
    }
  }

  /// Тап по ассистенту: реакция по характеру.
  void poke() {
    final options = switch (_t) {
      Temper.cheerful => <(Mood, Move)>[
        (Mood.happy, Move.jump),
        (Mood.surprised, Move.jump),
        (Mood.wink, Move.wiggle),
      ],
      Temper.sleepy => <(Mood, Move)>[
        (Mood.surprised, Move.none),
        (Mood.happy, Move.wiggle),
        (Mood.sleepy, Move.none),
      ],
      Temper.serious => <(Mood, Move)>[
        (Mood.surprised, Move.none),
        (Mood.wink, Move.none),
      ],
    };
    final o = options[_rnd.nextInt(options.length)];
    react(o.$1, move: o.$2);
  }

  // ── натяжение пальцем ──

  void _setPull(Offset global) {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final c = box.localToGlobal(box.size.center(Offset.zero));
    var d = (global - c) / (widget.size * 0.55);
    if (d.distance > 1) d = d / d.distance;
    setState(() {
      _pull = d;
      _held = true;
    });
  }

  void _release() {
    if (!_held) return;
    _releasePull = _pull;
    _held = false;
    _spring.value = 0;
    // недодемпфированная пружина: уходит через ноль и покачивается;
    // у серьёзной жёстче, у сонной вязче
    _spring.animateWith(
      SpringSimulation(
        SpringDescription(
          mass: 1,
          stiffness: 220,
          damping: switch (_t) {
            Temper.cheerful => 8,
            Temper.sleepy => 11,
            Temper.serious => 18,
          },
        ),
        0,
        1,
        0,
      ),
    );
    setState(() {});
  }

  // ── внутреннее ──

  void _scheduleBlink() {
    _blinkT?.cancel();
    final k = _t == Temper.serious ? 1.6 : (_t == Temper.sleepy ? 0.6 : 1.0);
    final ms = ((1800 + _rnd.nextInt(3200)) * k).toInt();
    _blinkT = Timer(Duration(milliseconds: ms), () async {
      if (!mounted) return;
      await _blinkOnce();
      if (mounted && _rnd.nextInt(4) == 0) await _blinkOnce();
      if (mounted) _scheduleBlink();
    });
  }

  Future<void> _blinkOnce() async {
    await _blink.forward();
    if (!mounted) return;
    await _blink.reverse();
  }

  void _scheduleGlance() {
    _glanceT?.cancel();
    final ms = ((2200 + _rnd.nextInt(3200)) * _glanceK).toInt();
    _glanceT = Timer(Duration(milliseconds: ms), () {
      if (!mounted) return;
      if (_mood == Mood.idle && !_held) {
        setState(() {
          _glance = Offset(
            (_rnd.nextDouble() * 2 - 1) * 0.9 / _glanceK,
            (_rnd.nextDouble() * 2 - 1) * 0.5 / _glanceK,
          );
        });
        Timer(Duration(milliseconds: 700 + _rnd.nextInt(700)), () {
          if (mounted) setState(() => _glance = Offset.zero);
        });
      }
      _scheduleGlance();
    });
  }

  void _armSleep() {
    _sleepT?.cancel();
    // сонная засыпает быстрее
    _sleepT = Timer(Duration(seconds: _t == Temper.sleepy ? 10 : 25), () {
      if (!mounted) return;
      if (_talking || _mood == Mood.thinking) {
        _armSleep();
        return;
      }
      _fallAsleep();
    });
  }

  void _fallAsleep() {
    _moodT?.cancel();
    _lookT?.cancel();
    setState(() {
      _mood = Mood.sleepy;
      _look = Offset.zero;
      _glance = Offset.zero;
    });
    // веки опускаются, тело оседает, полетели «z z z»
    _doze.forward();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Listener(
      onPointerDown: (e) {
        if (_mood == Mood.sleepy) {
          react(
            Mood.surprised,
            move: Move.jump,
            hold: const Duration(milliseconds: 900),
          );
        }
        _setPull(e.position);
      },
      onPointerMove: (e) {
        if (_held) _setPull(e.position);
      },
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: SizedBox(
          width: s,
          height: s,
          child: AnimatedBuilder(
            animation: Listenable.merge([
              _breath,
              _tick,
              _blink,
              _react,
              _talk,
              _spring,
              _doze,
              _zs,
            ]),
            builder: (context, _) => _body(s),
          ),
        ),
      ),
    );
  }

  Widget _body(double s) {
    final b = Curves.easeInOut.transform(_breath.value);
    final v = _react.value;
    final squish = (1 - Curves.elasticOut.transform(v)) * 0.12 * _lively;
    final pulse = _talk.value;
    final doze = Curves.easeInOut.transform(_doze.value);

    // натяжение: пока держим — по пальцу, после отпускания — пружина с перелётом
    final pull = _held ? _pull : _releasePull * (1 - _spring.value);

    // во сне дыхание глубже, тело оседает и еле заметно покачивается
    var dy = -b * s * (0.02 + 0.012 * doze) + doze * s * 0.02;
    var rot =
        (b - 0.5) * 0.02 * (1 - 0.5 * doze) +
        pull.dx * 0.07 +
        math.sin(2 * math.pi * _zs.value) * 0.015 * doze;
    switch (_move) {
      case Move.jump:
        dy -= math.sin(math.pi * v) * s * 0.12 * _lively;
      case Move.wiggle:
        rot += math.sin(v * math.pi * 6) * 0.10 * _lively * (1 - v);
      case Move.none:
        break;
    }

    final breathe = (1 + (0.025 + 0.012 * doze) * b) * (1 + 0.03 * pulse);
    final stretchX = 1 + 0.10 * pull.dx.abs() - 0.05 * pull.dy.abs();
    final stretchY = 1 + 0.10 * pull.dy.abs() - 0.05 * pull.dx.abs();
    final sx = (1 + squish) * breathe * stretchX * (1 + 0.015 * doze);
    final sy = (1 - squish) * breathe * stretchY * (1 - 0.02 * doze);

    final open = (1 - _blink.value * 0.95) * (1 - 0.14 * pulse);

    // куда смотрят глаза
    Offset look;
    if (_mood == Mood.sleepy || _mood == Mood.thinking) {
      look = Offset.zero;
    } else if (pull.distance > 0.02) {
      look = pull;
    } else if (_look != Offset.zero) {
      look = _look;
    } else {
      look = _glance;
    }

    // во сне краски чуть притухают
    final c = Color.lerp(widget.color, widget.dark, 0.18 * doze)!;
    final dark = Color.lerp(widget.dark, Colors.black, 0.12 * doze)!;
    final core = Color.lerp(dark, Colors.black, 0.08)!;
    final mid = Color.lerp(dark, c, 0.6)!;

    final body = Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(s * 0.36),
        // профиль снят с референса: яркая кайма сверху и по бокам, ядро смещено
        // вниз и тянется до нижнего края; самая тёмная точка чуть темнее `dark`
        gradient: RadialGradient(
          center: const Alignment(0, 0.44),
          radius: 0.73,
          colors: [core, dark, mid, c],
          stops: const [0.0, 0.28, 0.68, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(110),
            blurRadius: s * 0.13,
            offset: Offset(0, s * 0.035),
          ),
        ],
      ),
      child: Center(
        child: TweenAnimationBuilder<Offset>(
          tween: Tween<Offset>(end: look),
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          builder: (context, o, child) => Transform.translate(
            offset: Offset(o.dx * s * 0.08, o.dy * s * 0.06),
            child: child,
          ),
          child: _Eyes(
            mood: _mood,
            temper: _t,
            size: s,
            open: open,
            tick: _tick.value,
            doze: doze,
          ),
        ),
      ),
    );

    final stack = Stack(
      clipBehavior: Clip.none,
      children: [
        body,
        if (doze > 0.01)
          Positioned(
            right: -s * 0.06,
            top: -s * 0.48,
            child: _SleepZs(size: s, animation: _zs, visible: doze),
          ),
      ],
    );

    return Transform.translate(
      offset: Offset(pull.dx * s * 0.10, dy + pull.dy * s * 0.10),
      child: Transform.rotate(
        angle: rot,
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(sx, sy, 1),
          child: stack,
        ),
      ),
    );
  }
}

// ───────────────────────── глаза ─────────────────────────

// «z z z», которые рождаются у макушки и медленно улетают вверх.
class _SleepZs extends StatelessWidget {
  const _SleepZs({
    required this.size,
    required this.animation,
    required this.visible,
  });

  final double size;
  final Animation<double> animation;
  final double visible; // 0 — ещё не спит, 1 — уснул

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: size * 0.5,
        height: size * 0.56,
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) => Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < 3; i++)
                _z((animation.value + i / 3) % 1.0, i),
            ],
          ),
        ),
      ),
    );
  }

  Widget _z(double p, int i) {
    final fadeIn = (p / 0.16).clamp(0.0, 1.0);
    final fadeOut = ((1 - p) / 0.35).clamp(0.0, 1.0);
    final opacity = (fadeIn * fadeOut * visible * 0.9).clamp(0.0, 1.0);
    final rise = p * size * 0.42;
    final drift = math.sin(p * math.pi * 1.3 + i * 0.8) * size * 0.04;
    final scale = 0.6 + 0.4 * p;
    return Positioned(
      right: size * 0.03 + drift,
      bottom: rise,
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: -0.15 + 0.25 * p,
          child: Text(
            'z',
            style: TextStyle(
              color: Colors.white,
              fontSize: size * (0.09 + 0.035 * i) * scale,
              fontWeight: FontWeight.w600,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _Eyes extends StatelessWidget {
  const _Eyes({
    required this.mood,
    required this.temper,
    required this.size,
    required this.open,
    required this.tick,
    required this.doze,
  });

  final Mood mood;
  final Temper temper;
  final double size;
  final double open; // 1 — открыты, ~0 — закрыты (моргание)
  final double tick; // 0..1, непрерывные часы
  final double doze; // 0 — бодрствует, 1 — спит

  static const _ink = Color(0xFFDCDCDC);

  @override
  Widget build(BuildContext context) {
    // референс: капсула 32 × 86 на ассистенте 229 × 229, расстояние между центрами 72
    final w = size * 0.14;
    final h = size * 0.376;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _eye(w, h, left: true),
        SizedBox(width: size * 0.314 - w * 1.7),
        _eye(w, h, left: false),
      ],
    );
  }

  Widget _eye(double w, double h, {required bool left}) {
    final Widget child;
    switch (mood) {
      case Mood.happy:
        child = _arc(w);
      case Mood.wink:
        child = left ? _pill(w, h) : _arc(w);
      case Mood.surprised:
        child = _pill(w * 1.45, h * 0.8);
      case Mood.sleepy:
        // веки плавно опускаются по мере засыпания
        child = Transform.translate(
          key: ValueKey('sleep$left'),
          offset: Offset(0, h * 0.06 * doze),
          child: _pill(w * 1.12, h * 0.95, blink: false, close: doze),
        );
      case Mood.thinking:
        // глаза-точки качаются по очереди, как индикатор загрузки
        final dy = math.sin(2 * math.pi * (tick + (left ? 0 : 0.5))) * h * 0.12;
        child = Transform.translate(
          key: const ValueKey('think'),
          offset: Offset(0, dy),
          child: _pill(w * 1.15, w * 1.15, blink: false),
        );
      case Mood.idle:
        child = switch (temper) {
          Temper.cheerful => _pill(w, h),
          // полуприкрытые, внешние края вниз (как у vita на макете)
          Temper.sleepy => _shape(
            w * 1.5,
            h * 0.32,
            left ? -0.2 : 0.2,
            key: ValueKey('sleepy$left'),
          ),
          // скруглённые прямоугольники, верх наклонён к центру (как у iron)
          Temper.serious => _shape(
            w * 1.2,
            h * 0.55,
            left ? 0.12 : -0.12,
            key: ValueKey('serious$left'),
            radius: 0.38,
          ),
        };
    }
    return SizedBox(
      width: w * 1.7,
      height: h * 1.15,
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOutBack,
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: child,
        ),
      ),
    );
  }

  Widget _pill(double w, double h, {bool blink = true, double close = 0}) {
    return TweenAnimationBuilder<Offset>(
      key: const ValueKey('pill'),
      tween: Tween<Offset>(end: Offset(w, h)),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (context, v, _) {
        // close: 0 — глаз открыт, 1 — веко опущено до тонкой щёлочки
        final hh = math.max(
          v.dy * (blink ? open : 1) * (1 - 0.88 * close),
          3.0,
        );
        return Container(
          width: v.dx * (1 + 0.06 * close),
          height: hh,
          decoration: BoxDecoration(
            color: _ink,
            borderRadius: BorderRadius.circular(v.dx / 2),
          ),
        );
      },
    );
  }

  Widget _shape(
    double w,
    double h,
    double angle, {
    required Key key,
    double radius = 0.5,
  }) {
    return Transform.rotate(
      key: key,
      angle: angle,
      child: TweenAnimationBuilder<Offset>(
        tween: Tween<Offset>(end: Offset(w, h)),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        builder: (context, v, _) {
          final hh = math.max(v.dy * open, 3.0);
          return Container(
            width: v.dx,
            height: hh,
            decoration: BoxDecoration(
              color: _ink,
              borderRadius: BorderRadius.circular(math.min(v.dx, hh) * radius),
            ),
          );
        },
      ),
    );
  }

  Widget _arc(double w) {
    return CustomPaint(
      key: const ValueKey('arc'),
      size: Size(w * 1.5, w),
      painter: const _ArcPainter(_ink),
    );
  }
}

// Дуга «^» — радостный глаз.
class _ArcPainter extends CustomPainter {
  const _ArcPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final sw = size.width * 0.3;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(sw / 2, size.height - sw / 2)
      ..quadraticBezierTo(
        size.width / 2,
        -size.height * 0.45,
        size.width - sw / 2,
        size.height - sw / 2,
      );
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _ArcPainter old) => old.color != color;
}
