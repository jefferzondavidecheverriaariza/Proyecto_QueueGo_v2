import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/di/service_locator.dart';
import '../auth/auth_gate.dart';
import 'onboarding_screen.dart';
import 'splash_screen.dart';

enum _Stage { splash, onboarding, app }

/// Splash -> (primera vez) presentación -> login / panel.
class IntroGate extends StatefulWidget {
  final SharedPreferences preferences;

  const IntroGate({super.key, required this.preferences});

  @override
  State<IntroGate> createState() => _IntroGateState();
}

class _IntroGateState extends State<IntroGate> {
  static const String _doneKey = 'onboarding_done';

  _Stage _stage = _Stage.splash;

  void _afterSplash() {
    final done = widget.preferences.getBool(_doneKey) ?? false;
    final signedIn = ServiceLocator.facade.isSignedIn;

    setState(() => _stage = (done || signedIn) ? _Stage.app : _Stage.onboarding);
  }

  Future<void> _finishOnboarding() async {
    await widget.preferences.setBool(_doneKey, true);
    if (mounted) setState(() => _stage = _Stage.app);
  }

  @override
  Widget build(BuildContext context) {
    final Widget page;

    switch (_stage) {
      case _Stage.splash:
        page = SplashScreen(key: const ValueKey('splash'), onDone: _afterSplash);
      case _Stage.onboarding:
        page = OnboardingScreen(
          key: const ValueKey('onboarding'),
          onDone: _finishOnboarding,
        );
      case _Stage.app:
        page = const AuthGate(key: ValueKey('app'));
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      switchInCurve: Curves.easeOut,
      child: page,
    );
  }
}
