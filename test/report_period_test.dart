import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iona/report_page.dart';

void main() {
  testWidgets('period chips change the calendar summary', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ReportPage(theme: AccentTheme.blue)),
    );
    await tester.pump(const Duration(milliseconds: 1900));

    expect(find.text('30 дней'), findsOneWidget);
    expect(find.textContaining('/30'), findsOneWidget);

    await tester.tap(find.text('7 дней'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('/7'), findsOneWidget);
    expect(find.textContaining('/30'), findsNothing);
  });
}
