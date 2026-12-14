import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../onboarding/onboarding_controller.dart';
import '../onboarding/onboarding_screen.dart';
import '../shell/main_shell.dart';
import '../splash/splash_screen.dart';
import 'auth_controller.dart';
import 'login_screen.dart';

/// Auth status padi: Splash / Onboarding / Login / Main app.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _minSplashDone = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _minSplashDone = true);
    });
    context.read<AuthController>().restoreSession();
  }

  @override
  Widget build(BuildContext context) {
    final status = context.watch<AuthController>().status;
    final onboarding = context.watch<OnboardingController>();
    if (!_minSplashDone || status == AuthStatus.unknown) {
      return const SplashScreen();
    }
    if (status == AuthStatus.authenticated) {
      return const MainShell();
    }
    if (!onboarding.completed) {
      return OnboardingScreen(onFinished: onboarding.complete);
    }
    return const LoginScreen();
  }
}
