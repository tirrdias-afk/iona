import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:iona/main.dart';

void main() {
  testWidgets('home page renders', (WidgetTester tester) async {
    await tester.pumpWidget(const IodiApp());
    await tester.pump();

    expect(find.text('IONA'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
