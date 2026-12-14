import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/i18n/language_controller.dart';
import 'core/network/api_client.dart';
import 'core/storage/token_storage.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_gate.dart';
import 'features/auth/auth_repository.dart';
import 'features/onboarding/onboarding_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final themeController = ThemeController();
  await themeController.load();

  final languageController = LanguageController();
  await languageController.load();

  final onboardingController = OnboardingController();
  await onboardingController.load();

  final tokens = TokenStorage();
  final api = ApiClient(tokens);
  final authController = AuthController(AuthRepository(api, tokens));
  // Token expire aana (401) automatic-aa login screen-ku
  api.onUnauthorized = authController.handleSessionExpired;

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeController),
        ChangeNotifierProvider.value(value: languageController),
        ChangeNotifierProvider.value(value: onboardingController),
        ChangeNotifierProvider.value(value: authController),
        Provider.value(value: api),
      ],
      child: const PhishingProtectionApp(),
    ),
  );
}

class PhishingProtectionApp extends StatelessWidget {
  const PhishingProtectionApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeController>().mode;
    return MaterialApp(
      title: 'Phishing Protection',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: const AuthGate(),
    );
  }
}
