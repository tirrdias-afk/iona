import 'package:flutter/foundation.dart';

/// Приёмы по дням: дата (yyyy-MM-dd) → ассистент (iodi/vita/iron) → доля
/// дневной нормы 0..1. В Firestore лежит в users/{uid}/intakes/{дата}.
///
/// Сейчас приём отмечается тапом по карточке «норма на сегодня»; позже эти
/// данные должно присылать устройство IONA через [addIntake] в cloud.dart.
final intakes = ValueNotifier<Map<String, Map<String, double>>>({});

/// Сколько нормы добавляет один тап по карточке.
const intakeStep = 0.25;

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

double doseOn(
  String persona,
  DateTime day, [
  Map<String, Map<String, double>>? data,
]) => ((data ?? intakes.value)[dayKey(day)]?[persona] ?? 0).clamp(0.0, 1.0);

/// Последние [n] дней (от старых к сегодняшнему).
List<double> lastDays(
  String persona,
  int n, {
  DateTime? today,
  Map<String, Map<String, double>>? data,
}) {
  final t = _day(today ?? DateTime.now());
  return [
    for (var i = n - 1; i >= 0; i--)
      doseOn(persona, t.subtract(Duration(days: i)), data),
  ];
}

/// Сколько дней подряд (до сегодня включительно) была хоть какая-то доза.
/// Если сегодня ещё не принимал — серия считается со вчера.
int streakFor(
  String persona, {
  DateTime? today,
  Map<String, Map<String, double>>? data,
}) {
  var d = _day(today ?? DateTime.now());
  if (doseOn(persona, d, data) <= 0) d = d.subtract(const Duration(days: 1));
  var n = 0;
  while (doseOn(persona, d, data) > 0) {
    n++;
    d = d.subtract(const Duration(days: 1));
  }
  return n;
}

/// Средний процент нормы с 1-го числа месяца по сегодня.
double monthPercent(
  String persona, {
  DateTime? today,
  Map<String, Map<String, double>>? data,
}) {
  final t = _day(today ?? DateTime.now());
  final days = lastDays(persona, t.day, today: t, data: data);
  return days.reduce((a, b) => a + b) / days.length * 100;
}

/// Доли нормы по дням текущей недели: ПН … ВС (будущие дни = 0).
List<double> currentWeek(
  String persona, {
  DateTime? today,
  Map<String, Map<String, double>>? data,
}) {
  final t = _day(today ?? DateTime.now());
  final monday = t.subtract(Duration(days: t.weekday - 1));
  return [
    for (var i = 0; i < 7; i++)
      doseOn(persona, monday.add(Duration(days: i)), data),
  ];
}

/// Новое значение после ещё одного приёма (не больше 100%).
double addedDose(double current, double amount) =>
    (current + amount).clamp(0.0, 1.0);
