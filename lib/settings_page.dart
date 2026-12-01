import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_settings.dart';
import 'main.dart'; // personas, IodiAvatar

// ─────────────────────────────────────────────────────────────
// Экран «account» и его подстраницы, перенесённые из проекта flut.
// Визуально приведены к стилю iona: чёрный фон, карточки #141414,
// моно-заголовки с трекингом, акцент — цвет текущего ассистента.
// ─────────────────────────────────────────────────────────────

const _card = Color(0xFF141414);
const _inner = Color(0xFF242424);
const _label = Color(0xFFE6E6E6);
const _muted = Color(0xFF929292);
const _mono = 'monospace';

/// Акцент подстраниц: задаётся цветом активного ассистента при входе.
final ValueNotifier<Color> settingsAccent =
    ValueNotifier<Color>(personas.first.color);

Color get _accent => settingsAccent.value;

void _go(BuildContext context, Widget page) {
  Navigator.of(context).push(
    PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      reverseTransitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, animation, _, child) {
        final curved =
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

void _toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(text),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
    ),
  );
}

// ───────────────────────── общие элементы ─────────────────────────

class _Shell extends StatelessWidget {
  const _Shell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final w = math.min(MediaQuery.of(context).size.width, 480.0);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: w,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.5),
                        radius: 0.95,
                        colors: [
                          _accent.withValues(alpha: 0.10),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          _BackButton(accent: _accent),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              title.toUpperCase(),
                              style: TextStyle(
                                color: _label.withValues(alpha: 0.85),
                                fontFamily: _mono,
                                fontSize: 12,
                                letterSpacing: 2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Expanded(child: child),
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

class _BackButton extends StatelessWidget {
  const _BackButton({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).maybePop(),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Icon(Icons.arrow_back_ios_new_rounded,
              size: 14, color: accent.withValues(alpha: 0.9)),
        ),
      );
}

Widget _section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 0, 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: _muted,
          fontFamily: _mono,
          fontSize: 10,
          letterSpacing: 1.6,
        ),
      ),
    );

class _Item extends StatelessWidget {
  const _Item(
    this.icon,
    this.label, {
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: _card,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: _accent.withValues(alpha: 0.85)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label,
                            style: const TextStyle(fontSize: 15, color: _label)),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(subtitle!,
                              style: const TextStyle(
                                  fontSize: 12, color: _muted)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  trailing ??
                      Icon(Icons.chevron_right,
                          size: 18, color: Colors.white.withValues(alpha: 0.4)),
                ],
              ),
            ),
          ),
        ),
      );
}

class _ToggleItem extends StatelessWidget {
  const _ToggleItem(this.icon, this.label, this.notifier);

  final IconData icon;
  final String label;
  final ValueNotifier<bool> notifier;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: notifier,
        builder: (_, value, _) => _Item(
          icon,
          label,
          trailing: SizedBox(
            width: 44,
            height: 28,
            child: Switch(
              value: value,
              onChanged: (v) {
                feedbackTap();
                notifier.value = v;
              },
              activeThumbColor: _accent,
              activeTrackColor: _accent.withValues(alpha: 0.45),
            ),
          ),
          onTap: () {
            feedbackTap();
            notifier.value = !value;
          },
        ),
      );
}

class _ChipsRow extends StatelessWidget {
  const _ChipsRow(this.options, this.notifier);

  final List<String> options;
  final ValueNotifier<String> notifier;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: notifier,
        builder: (_, value, _) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in options)
              ChoiceChip(
                label: Text(option),
                selected: value == option,
                showCheckmark: false,
                selectedColor: _accent.withValues(alpha: 0.85),
                backgroundColor: _inner,
                checkmarkColor: Colors.black,
                side: BorderSide.none,
                labelStyle: TextStyle(
                  color: value == option ? Colors.black : _label,
                  fontSize: 13,
                ),
                onSelected: (_) {
                  feedbackTap();
                  notifier.value = option;
                },
              ),
          ],
        ),
      );
}

class _PillButton extends StatelessWidget {
  const _PillButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: onTap,
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: Center(
                child: Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.black,
                    fontFamily: _mono,
                    fontSize: 11,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

// ───────────────────────── account ─────────────────────────

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.onLogout});

  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'account',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            ValueListenableBuilder<String>(
              valueListenable: settingsUserName,
              builder: (context, name, _) => _Item(
                Icons.person_outline,
                name,
                subtitle: settingsUserEmail,
                onTap: () =>
                    _go(context, ProfilePage(onLogout: onLogout)),
              ),
            ),
            _section('health'),
            _Item(Icons.favorite_border, 'health information',
                onTap: () => _go(context, const HealthInfoPage())),
            _section('general'),
            _Item(Icons.tune, 'preference',
                onTap: () => _go(context, const PreferencePage())),
            _Item(Icons.mail_outline, 'message',
                onTap: () => _go(context, const MessagePage())),
            _section('data and confidentiality'),
            _Item(Icons.lock_outline, 'security',
                onTap: () => _go(context, const SecurityPage())),
            _Item(Icons.analytics_outlined, 'data analysis',
                onTap: () => _go(context, const DataAnalysisPage())),
            _section('support options'),
            _Item(Icons.help_outline, 'help and answers',
                onTap: () => _go(context, const HelpPage())),
            _Item(Icons.system_update, 'app update',
                onTap: () => _go(context, const UpdatePage())),
            _Item(Icons.info_outline, 'description',
                onTap: () => _go(context, const DescriptionPage())),
          ],
        ),
      );
}

// ───────────────────────── profile ─────────────────────────

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, this.onLogout});

  final VoidCallback? onLogout;

  void _editName(BuildContext context) {
    final controller = TextEditingController(text: settingsUserName.value);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(c).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'EDIT NAME',
              style: TextStyle(
                color: _label.withValues(alpha: 0.85),
                fontFamily: _mono,
                fontSize: 11,
                letterSpacing: 1.6,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              style: const TextStyle(color: _label),
              decoration: InputDecoration(
                filled: true,
                fillColor: _inner,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            _PillButton(
              label: 'save',
              onTap: () {
                if (controller.text.trim().isNotEmpty) {
                  settingsUserName.value = controller.text.trim();
                }
                Navigator.pop(c);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _card,
        title: const Text('Log out?', style: TextStyle(color: _label)),
        content: const Text('You will return to the onboarding.',
            style: TextStyle(color: _muted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.of(context).popUntil((route) => route.isFirst);
              onLogout?.call();
            },
            child: Text('log out', style: TextStyle(color: _accent)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'profile',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(Icons.person, size: 44, color: _accent),
              ),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<String>(
              valueListenable: settingsUserName,
              builder: (_, name, _) => Center(
                child: Text(name,
                    style: const TextStyle(
                        fontSize: 22, color: _label, fontWeight: FontWeight.w500)),
              ),
            ),
            const Center(
              child: Text(settingsUserEmail,
                  style: TextStyle(color: _muted, fontSize: 14)),
            ),
            _section('profile'),
            _Item(Icons.edit_outlined, 'edit profile',
                onTap: () => _editName(context)),
            _section('more'),
            _Item(Icons.privacy_tip_outlined, 'privacy policy',
                onTap: () => _go(context, const PrivacyPage())),
            _ToggleItem(
                Icons.verified_user_outlined, 'two-step authentication', twoStep),
            const SizedBox(height: 20),
            _Item(Icons.logout, 'log out of account',
                onTap: () => _logout(context)),
          ],
        ),
      );
}

// ───────────────────────── health information ─────────────────────────

class HealthInfoPage extends StatefulWidget {
  const HealthInfoPage({super.key});

  @override
  State<HealthInfoPage> createState() => _HealthInfoPageState();
}

class _HealthInfoPageState extends State<HealthInfoPage> {
  static const _fields = {
    'age': 'age',
    'height': 'height (cm)',
    'weight': 'weight (kg)',
    'water': 'daily water goal (ml)',
  };

  late final Map<String, TextEditingController> _controllers = {
    for (final key in _fields.keys)
      key: TextEditingController(text: healthInfo.value[key] ?? ''),
  };

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'health information',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            for (final entry in _fields.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: _controllers[entry.key],
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: _label),
                  decoration: InputDecoration(
                    labelText: entry.key == 'water'
                        ? 'daily water goal (${appUnits.value})'
                        : entry.value,
                    labelStyle: const TextStyle(color: _muted),
                    filled: true,
                    fillColor: _inner,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            _PillButton(
              label: 'save',
              onTap: () {
                healthInfo.value = {
                  for (final entry in _controllers.entries)
                    entry.key: entry.value.text.trim(),
                };
                _toast(context, 'saved');
                Navigator.pop(context);
              },
            ),
          ],
        ),
      );
}

// ───────────────────────── preference ─────────────────────────

class PreferencePage extends StatelessWidget {
  const PreferencePage({super.key});

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'preference',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            _section('language'),
            _ChipsRow(['Қазақша', 'Русский', 'English'], appLang),
            _section('units'),
            _ChipsRow(['ml', 'oz'], appUnits),
            _section('feedback'),
            _ToggleItem(Icons.volume_up_outlined, 'sound', prefSound),
            _ToggleItem(Icons.vibration, 'vibration', prefHaptic),
          ],
        ),
      );
}

// ───────────────────────── message ─────────────────────────

class MessagePage extends StatelessWidget {
  const MessagePage({super.key});

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'message',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            _ToggleItem(
                Icons.notifications_none, 'reminders', remind),
            _ToggleItem(Icons.chat_bubble_outline,
                'messages from assistants', botMsgs),
            _ToggleItem(
                Icons.summarize_outlined, 'daily report', dailyReport),
            _Item(
              Icons.access_time,
              'reminder time',
              trailing: ValueListenableBuilder<TimeOfDay>(
                valueListenable: reminderTime,
                builder: (context, time, _) => Text(
                  time.format(context),
                  style: const TextStyle(color: _label, fontSize: 13),
                ),
              ),
              onTap: () async {
                final time = await showTimePicker(
                  context: context,
                  initialTime: reminderTime.value,
                );
                if (time != null) reminderTime.value = time;
              },
            ),
          ],
        ),
      );
}

// ───────────────────────── security ─────────────────────────

class SecurityPage extends StatelessWidget {
  const SecurityPage({super.key});

  void _deleteData(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _card,
        title: const Text('Delete my data?',
            style: TextStyle(color: _label)),
        content: const Text(
          'Your saved health information will be removed from this app.',
          style: TextStyle(color: _muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('cancel'),
          ),
          TextButton(
            onPressed: () {
              healthInfo.value = {};
              Navigator.pop(dialogContext);
              _toast(context, 'data deleted');
            },
            child: Text('delete', style: TextStyle(color: _accent)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'security',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            _ToggleItem(Icons.verified_user_outlined,
                'two-step authentication', twoStep),
            _ToggleItem(
                Icons.pin_outlined, 'lock app with PIN', appLock),
            _section('danger zone'),
            _Item(Icons.delete_outline, 'delete my data',
                onTap: () => _deleteData(context)),
          ],
        ),
      );
}

// ───────────────────────── data analysis ─────────────────────────

class DataAnalysisPage extends StatelessWidget {
  const DataAnalysisPage({super.key});

  void _export(BuildContext context) {
    final data = healthInfo.value;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _card,
        title: const Text('My data', style: TextStyle(color: _label)),
        content: Text(
          data.isEmpty
              ? 'No data saved yet.'
              : data.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
          style: const TextStyle(color: _label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('ok'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'data analysis',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            _ToggleItem(Icons.bar_chart, 'anonymous usage analytics',
                analytics),
            _ToggleItem(
                Icons.lightbulb_outline, 'personalized tips', tips),
            _Item(Icons.download_outlined, 'export my data',
                onTap: () => _export(context)),
          ],
        ),
      );
}

// ───────────────────────── help and answers ─────────────────────────

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  static const _faq = [
    [
      'How do I connect a device?',
      'After login, choose your device on the connect screen and press connect.'
    ],
    [
      'What do IODI, VITA and IRON do?',
      'IODI is in charge of iodine, VITA of vitamins and IRON of iron. '
          'IONA keeps an eye on all three.'
    ],
    [
      'How does the streak work?',
      'The streak counts the days in a row when you reach your daily norm.'
    ],
    [
      'How do I change my name?',
      'Open account, tap your name, then edit profile.'
    ],
    [
      'How do I delete my data?',
      'Go to security and press delete my data.'
    ],
  ];

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'help and answers',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            for (final question in _faq)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: _card,
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    shape: const Border(),
                    collapsedShape: const Border(),
                    iconColor: _accent,
                    collapsedIconColor: _muted,
                    title: Text(question[0],
                        style: const TextStyle(color: _label, fontSize: 14)),
                    childrenPadding:
                        const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    expandedAlignment: Alignment.centerLeft,
                    children: [
                      Text(question[1],
                          style: const TextStyle(color: _muted, fontSize: 13))
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
}

// ───────────────────────── app update ─────────────────────────

class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key});

  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  bool _busy = false;
  String _message = '';

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _message = '';
    });
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = 'You have the latest version.';
    });
  }

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'app update',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IodiAvatar(
                        color: personas.first.color,
                        dark: personas.first.dark,
                        temper: personas.first.temper,
                        size: 108,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'IONA',
                        style: TextStyle(
                          color: _label,
                          fontFamily: _mono,
                          fontSize: 18,
                          letterSpacing: 3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text('version 1.0.0',
                          style: TextStyle(color: _muted, fontSize: 13)),
                      const SizedBox(height: 14),
                      Text(_message,
                          style: const TextStyle(color: _label, fontSize: 14)),
                    ],
                  ),
                ),
              ),
              _PillButton(
                label: _busy ? 'checking...' : 'check for updates',
                onTap: _busy ? null : _check,
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      );
}

// ───────────────────────── description ─────────────────────────

class DescriptionPage extends StatelessWidget {
  const DescriptionPage({super.key});

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'description',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Center(
              child: IodiAvatar(
                color: personas.first.color,
                dark: personas.first.dark,
                temper: personas.first.temper,
                size: 108,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'IONA is your personal assistant for health support. '
              'Three small helpers work with her: IODI (iodine), VITA '
              '(vitamins) and IRON (iron). Together they help you follow '
              'your daily norm, keep a streak and see your progress '
              'during the month.',
              style: TextStyle(color: _label, fontSize: 15, height: 1.5),
            ),
            const SizedBox(height: 16),
            const Text(
              'IONA does not replace a doctor. For medical questions, '
              'please consult a specialist.',
              style: TextStyle(color: _muted, fontSize: 13, height: 1.5),
            ),
          ],
        ),
      );
}

// ───────────────────────── privacy policy ─────────────────────────

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) => _Shell(
        title: 'privacy policy',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: const [
            Text(
              'Replace this text with your real privacy policy: what data '
              'IONA collects, why it is collected, how long it is stored '
              'and how a user can delete it.',
              style: TextStyle(color: _label, fontSize: 15, height: 1.5),
            ),
          ],
        ),
      );
}
