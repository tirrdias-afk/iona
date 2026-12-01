import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iona/home_page.dart';
import 'package:iona/main.dart';

void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }

  testWidgets('each dashboard opens the same-color assistant page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HomePage()));
    await tester.pump(const Duration(milliseconds: 100));

    final s = 402 / 252;
    final mascot = Offset((137 + 50.5) * s, 8 + (440 + 50.5) * s);

    for (var i = 0; i < personas.length; i++) {
      if (i > 0) {
        await tester.drag(find.byType(PageView), const Offset(-402, 0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
      }

      await tester.tapAt(mascot);
      await settle(tester);
      await settle(tester);

      final avatars = tester
          .widgetList<IodiAvatar>(find.byType(IodiAvatar))
          .toList();
      final centers = find
          .byType(IodiAvatar)
          .evaluate()
          .map((e) => tester.getCenter(find.byWidget(e.widget)))
          .toList();
      var best = 0;
      for (var k = 1; k < centers.length; k++) {
        if ((centers[k].dx - 201).abs() < (centers[best].dx - 201).abs()) {
          best = k;
        }
      }
      debugPrint(
        'dashboard $i: centered avatar color ${avatars[best].color} '
        'expected ${personas[i].color}',
      );
      expect(avatars[best].color, personas[i].color);

      Navigator.of(tester.element(find.byType(AssistantPage))).pop();
      await settle(tester);
    }
  });
}
