import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iona/home_page.dart';
import 'package:iona/main.dart';

void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }

  testWidgets('each dashboard mascot opens its own assistant', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pump(const Duration(milliseconds: 100));

    final s = 402 / 252;
    final mascot = Offset((137 + 50.5) * s, 8 + (440 + 50.5) * s);

    for (var i = 0; i < 3; i++) {
      if (i > 0) {
        await tester.drag(find.byType(PageView), const Offset(-402, 0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
      }
      await tester.tapAt(mascot);
      await settle(tester);
      await settle(tester);

      expect(find.byType(AssistantPage), findsOneWidget);
      final page = tester.widget<AssistantPage>(find.byType(AssistantPage));
      debugPrint('dashboard $i -> initialIndex ${page.initialIndex}');
      expect(page.initialIndex, i);

      Navigator.of(tester.element(find.byType(AssistantPage))).pop();
      await settle(tester);
    }
  });

  testWidgets('tapping around the mascot also opens the assistant', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pump(const Duration(milliseconds: 100));

    final s = 402 / 252;
    // чуть выше и левее центра маскота — край зоны нажатия
    final edge = Offset((137 + 6) * s, 8 + (440 + 8) * s);
    await tester.tapAt(edge);
    await settle(tester);
    await settle(tester);
    expect(find.byType(AssistantPage), findsOneWidget);
    expect(
      tester.widget<AssistantPage>(find.byType(AssistantPage)).initialIndex,
      0,
    );
  });

  testWidgets('tapping the assistant name opens its page', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.drag(find.byType(PageView), const Offset(-402, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    await tester.tap(find.text('vita'));
    await settle(tester);
    await settle(tester);

    expect(find.byType(AssistantPage), findsOneWidget);
    expect(
      tester.widget<AssistantPage>(find.byType(AssistantPage)).initialIndex,
      1,
    );
  });
}
