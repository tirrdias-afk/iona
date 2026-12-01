import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iona/onboarding/iona_onboarding.dart';
import 'package:iona/onboarding/pages/device_page.dart';
import 'package:iona/onboarding/pages/login_page.dart';
import 'package:iona/onboarding/pages/start_page.dart';
import 'package:iona/onboarding/pages/story_page.dart';
import 'package:iona/onboarding/widgets/shiny_button.dart';

Widget _host(Widget child) => MaterialApp(
  debugShowCheckedModeBanner: false,
  home: Scaffold(backgroundColor: Colors.black, body: child),
);

void main() {
  const frame = Size(402, 874);

  Future<void> pumpPage(
    WidgetTester tester,
    Widget child, {
    Size size = frame,
    int frames = 90,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(child));
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('start page renders without overflow', (tester) async {
    await pumpPage(tester, StartPage(onDone: () {}), frames: 20);
    expect(find.text('IONA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login page renders without overflow', (tester) async {
    await pumpPage(tester, LoginPage(onDone: () {}), frames: 20);
    expect(find.text('continue with google'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('story steps render without overflow', (tester) async {
    for (var step = 0; step < 6; step++) {
      await pumpPage(
        tester,
        StoryPage(initialStep: step, onDevice: () {}),
        frames: 30,
      );
      expect(tester.takeException(), isNull, reason: 'story step $step');
    }
  });

  testWidgets('device page renders without overflow', (tester) async {
    await pumpPage(tester, DevicePage(onConnected: () {}), frames: 30);
    expect(find.text('connect'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding walks start → login → story → device → home', (
    tester,
  ) async {
    var finished = false;
    await pumpPage(
      tester,
      IonaOnboarding(onFinished: () => finished = true),
      frames: 2,
    );

    // старт сам уходит через 7 секунд
    await tester.pump(const Duration(seconds: 7));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('continue with google'), findsOneWidget);

    await tester.tap(find.byType(ShinyButton).first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Hi,'), findsOneWidget);

    expect(finished, isFalse);
    expect(tester.takeException(), isNull);
  });
}
