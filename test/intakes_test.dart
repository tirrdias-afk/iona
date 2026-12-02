import 'package:flutter_test/flutter_test.dart';
import 'package:iona/intakes.dart';

void main() {
  final today = DateTime(2026, 12, 10); // четверг
  final data = <String, Map<String, double>>{
    '2026-12-10': {'iodi': 0.5},
    '2026-12-09': {'iodi': 1.0, 'iron': 0.25},
    '2026-12-08': {'iodi': 0.25},
    '2026-12-06': {'iodi': 1.0},
    '2026-12-01': {'vita': 1.0},
  };

  test('day keys are zero padded', () {
    expect(dayKey(DateTime(2026, 3, 7)), '2026-03-07');
  });

  test('last days go from oldest to today', () {
    expect(lastDays('iodi', 3, today: today, data: data), [0.25, 1.0, 0.5]);
  });

  test('streak counts consecutive days and tolerates no dose yet today', () {
    expect(streakFor('iodi', today: today, data: data), 3);
    expect(streakFor('iron', today: today, data: data), 1); // только вчера
    expect(streakFor('vita', today: today, data: data), 0);
  });

  test('month percent averages from the 1st to today', () {
    expect(monthPercent('vita', today: today, data: data), closeTo(10, 1e-9));
  });

  test('current week runs Monday to Sunday', () {
    final week = currentWeek('iodi', today: today, data: data);
    expect(week, hasLength(7));
    // ПН 7, ВТ 8, СР 9, ЧТ 10 (сегодня), дальше будущие дни
    expect(week, [0, 0.25, 1.0, 0.5, 0, 0, 0]);
  });

  test('a dose never goes above 100%', () {
    expect(addedDose(0.9, 0.25), 1.0);
    expect(addedDose(0.25, 0.25), 0.5);
  });
}
