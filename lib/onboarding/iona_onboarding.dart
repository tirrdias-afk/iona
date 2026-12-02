import 'package:flutter/material.dart';

import 'pages/device_page.dart';
import 'pages/login_page.dart';
import 'pages/start_page.dart';
import 'pages/story_page.dart';
import 'widgets/design_stage.dart';

enum OnboardingPage { start, login, story, device }

/// Онбординг IONA: старт → вход → знакомство → подключение устройства.
class IonaOnboarding extends StatefulWidget {
  const IonaOnboarding({
    super.key,
    required this.onFinished,
    this.initialPage = OnboardingPage.start,
    this.initialStoryStep = 0,
    this.onGoogleSignIn,
  });

  final VoidCallback onFinished;
  final OnboardingPage initialPage;
  final int initialStoryStep;

  /// Вход через Google на экране логина (текст ошибки или null).
  final Future<String?> Function()? onGoogleSignIn;

  @override
  State<IonaOnboarding> createState() => _IonaOnboardingState();
}

class _IonaOnboardingState extends State<IonaOnboarding> {
  late OnboardingPage _page = widget.initialPage;

  void _go(OnboardingPage next) {
    if (_page == next) return;
    setState(() => _page = next);
  }

  Widget _pageFor(OnboardingPage page) {
    switch (page) {
      case OnboardingPage.start:
        return StartPage(
          key: const ValueKey('start'),
          onDone: () {
            if (_page == OnboardingPage.start) _go(OnboardingPage.login);
          },
        );
      case OnboardingPage.login:
        return LoginPage(
          key: const ValueKey('login'),
          onGoogle: widget.onGoogleSignIn,
          onDone: () {
            if (_page == OnboardingPage.login) _go(OnboardingPage.story);
          },
        );
      case OnboardingPage.story:
        return StoryPage(
          key: const ValueKey('story'),
          initialStep: widget.initialStoryStep,
          onDevice: () {
            if (_page == OnboardingPage.story) _go(OnboardingPage.device);
          },
        );
      case OnboardingPage.device:
        return DevicePage(
          key: const ValueKey('device'),
          onConnected: () {
            if (_page == OnboardingPage.device) widget.onFinished();
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: DesignStage(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 700),
          switchInCurve: Curves.ease,
          switchOutCurve: Curves.ease,
          layoutBuilder: (current, previous) =>
              Stack(fit: StackFit.expand, children: [...previous, ?current]),
          child: _pageFor(_page),
        ),
      ),
    );
  }
}
