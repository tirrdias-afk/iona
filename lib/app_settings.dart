import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const settingsUserEmail = 'example@gmail.com';
const appLanguages = ['Қазақша', 'Русский', 'English'];
const appUnitOptions = ['ml', 'oz'];

final ValueNotifier<String> settingsUserName =
    ValueNotifier<String>('Example Name');
final ValueNotifier<Map<String, String>> healthInfo =
    ValueNotifier<Map<String, String>>({});
final ValueNotifier<String> appLang = ValueNotifier<String>('Русский');
final ValueNotifier<String> appUnits = ValueNotifier<String>('ml');
final ValueNotifier<bool> prefSound = ValueNotifier<bool>(true);
final ValueNotifier<bool> prefHaptic = ValueNotifier<bool>(true);
final ValueNotifier<bool> remind = ValueNotifier<bool>(true);
final ValueNotifier<bool> botMsgs = ValueNotifier<bool>(true);
final ValueNotifier<bool> dailyReport = ValueNotifier<bool>(false);
final ValueNotifier<TimeOfDay> reminderTime =
    ValueNotifier<TimeOfDay>(const TimeOfDay(hour: 9, minute: 0));
final ValueNotifier<bool> twoStep = ValueNotifier<bool>(false);
final ValueNotifier<bool> appLock = ValueNotifier<bool>(false);
final ValueNotifier<bool> analytics = ValueNotifier<bool>(true);
final ValueNotifier<bool> tips = ValueNotifier<bool>(true);

final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void feedbackTap() {
  if (prefHaptic.value) unawaited(HapticFeedback.selectionClick());
  if (prefSound.value) unawaited(SystemSound.play(SystemSoundType.click));
}

void hapticImpact() {
  if (prefHaptic.value) unawaited(HapticFeedback.mediumImpact());
  if (prefSound.value) unawaited(SystemSound.play(SystemSoundType.click));
}

Future<void> initAppSettings() async {
  final prefs = await SharedPreferences.getInstance();

  settingsUserName.value =
      prefs.getString('settings.user_name') ?? settingsUserName.value;
  final savedHealth = prefs.getString('settings.health_info');
  if (savedHealth != null) {
    try {
      final decoded = jsonDecode(savedHealth) as Map<String, dynamic>;
      healthInfo.value = {
        for (final entry in decoded.entries) entry.key: '${entry.value}',
      };
    } catch (_) {}
  }
  final savedLang = prefs.getString('settings.lang');
  if (savedLang != null && appLanguages.contains(savedLang)) {
    appLang.value = savedLang;
  }
  final savedUnits = prefs.getString('settings.units');
  if (savedUnits != null && appUnitOptions.contains(savedUnits)) {
    appUnits.value = savedUnits;
  }
  final minutes = prefs.getInt('settings.reminder_minutes');
  if (minutes != null &&
      minutes >= 0 &&
      minutes < 24 * 60 &&
      minutes ~/ 60 < 24) {
    reminderTime.value =
        TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
  }
  prefSound.value = prefs.getBool('settings.sound') ?? prefSound.value;
  prefHaptic.value = prefs.getBool('settings.haptic') ?? prefHaptic.value;
  remind.value = prefs.getBool('settings.remind') ?? remind.value;
  botMsgs.value = prefs.getBool('settings.bot_msgs') ?? botMsgs.value;
  dailyReport.value = prefs.getBool('settings.daily_report') ?? dailyReport.value;
  twoStep.value = prefs.getBool('settings.two_step') ?? twoStep.value;
  appLock.value = prefs.getBool('settings.app_lock') ?? appLock.value;
  analytics.value = prefs.getBool('settings.analytics') ?? analytics.value;
  tips.value = prefs.getBool('settings.tips') ?? tips.value;

  _bindString(prefs, 'settings.user_name', settingsUserName);
  _bindMap(prefs, 'settings.health_info', healthInfo);
  _bindString(prefs, 'settings.lang', appLang);
  _bindString(prefs, 'settings.units', appUnits);
  _bindBool(prefs, 'settings.sound', prefSound);
  _bindBool(prefs, 'settings.haptic', prefHaptic);
  _bindBool(prefs, 'settings.remind', remind);
  _bindBool(prefs, 'settings.bot_msgs', botMsgs);
  _bindBool(prefs, 'settings.daily_report', dailyReport);
  _bindBool(prefs, 'settings.two_step', twoStep);
  _bindBool(prefs, 'settings.app_lock', appLock);
  _bindBool(prefs, 'settings.analytics', analytics);
  _bindBool(prefs, 'settings.tips', tips);
  reminderTime.addListener(() {
    final value = reminderTime.value;
    unawaited(
      prefs.setInt(
        'settings.reminder_minutes',
        value.hour * 60 + value.minute,
      ),
    );
  });

  _reminders.start();
}

void _bindString(
  SharedPreferences prefs,
  String key,
  ValueNotifier<String> notifier,
) {
  notifier.addListener(() => unawaited(prefs.setString(key, notifier.value)));
}

void _bindBool(
  SharedPreferences prefs,
  String key,
  ValueNotifier<bool> notifier,
) {
  notifier.addListener(() => unawaited(prefs.setBool(key, notifier.value)));
}

void _bindMap(
  SharedPreferences prefs,
  String key,
  ValueNotifier<Map<String, String>> notifier,
) {
  notifier.addListener(() => unawaited(prefs.setString(key, jsonEncode(notifier.value))));
}

final _ReminderScheduler _reminders = _ReminderScheduler();

/// Напоминания работают пока приложение открыто: без нативных уведомлений.
class _ReminderScheduler {
  Timer? _timer;

  void start() {
    stop();
    remind.addListener(_reschedule);
    dailyReport.addListener(_reschedule);
    reminderTime.addListener(_reschedule);
    _schedule();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    remind.removeListener(_reschedule);
    dailyReport.removeListener(_reschedule);
    reminderTime.removeListener(_reschedule);
  }

  void _reschedule() {
    _timer?.cancel();
    _timer = null;
    _schedule();
  }

  void _schedule() {
    if (!remind.value && !dailyReport.value) return;
    final now = DateTime.now();
    var next = DateTime(
      now.year,
      now.month,
      now.day,
      reminderTime.value.hour,
      reminderTime.value.minute,
    );
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    _timer = Timer(next.difference(now), () {
      if (remind.value) _show('Time to check your daily norm');
      if (dailyReport.value) _show('Your daily report is ready');
      _reschedule();
    });
  }

  void _show(String text) {
    appMessengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }
}
