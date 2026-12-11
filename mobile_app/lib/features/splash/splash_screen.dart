import 'package:material_ui/material_ui.dart';

import '../../core/i18n/i18n_extension.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.s;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shield_outlined, size: 96, color: theme.colorScheme.primary),
            const SizedBox(height: 24),
            Text(s.appName, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(s.tagline, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 32),
            const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ),
      ),
    );
  }
}
