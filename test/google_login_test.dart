import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iona/onboarding/pages/login_page.dart';
import 'package:iona/onboarding/widgets/shiny_button.dart';

Future<void> _pumpLogin(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(402, 874);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(backgroundColor: Colors.black, body: page),
    ),
  );
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('google button continues only after successful sign-in', (
    tester,
  ) async {
    var done = 0;
    var calls = 0;
    await _pumpLogin(
      tester,
      LoginPage(
        onDone: () => done++,
        onGoogle: () async {
          calls++;
          return null;
        },
      ),
    );
    await tester.tap(find.byType(ShinyButton).first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(calls, 1);
    expect(done, 1);
  });

  testWidgets('failed sign-in shows error and lets the user retry', (
    tester,
  ) async {
    var done = 0;
    var calls = 0;
    await _pumpLogin(
      tester,
      LoginPage(
        onDone: () => done++,
        onGoogle: () async {
          calls++;
          return 'Sign-in cancelled';
        },
      ),
    );
    await tester.tap(find.byType(ShinyButton).first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(done, 0);
    expect(find.text('Sign-in cancelled'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byType(ShinyButton).first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(calls, 2);
    expect(done, 0);
  });
}
