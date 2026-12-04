import 'package:material_ui/material_ui.dart';

import '../shell/main_shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainShell()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shield_outlined, size: 96, color: theme.colorScheme.primary),
            const SizedBox(height: 24),
            Text('Phishing Protection', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text('Browse safely', style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
