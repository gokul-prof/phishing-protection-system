import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import '../../core/i18n/language_controller.dart';
import '../../core/theme/theme_controller.dart';
import '../auth/auth_controller.dart';
import '../auth/logout_dialog.dart';
import '../auth/profile_screen.dart';
import '../devices/devices_screen.dart';
import '../onboarding/onboarding_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final theme = Theme.of(context);
    final themeController = context.watch<ThemeController>();
    final languageController = context.watch<LanguageController>();
    final user = context.watch<AuthController>().user;
    return Scaffold(
      appBar: AppBar(title: Text(s.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(s.account, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(user?.fullName ?? ''),
              subtitle: Text(user?.email ?? ''),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.devices),
              title: Text(s.myDevices),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DevicesScreen()),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(s.appTour),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                final navigator = Navigator.of(context);
                navigator.push(
                  MaterialPageRoute(
                    builder: (_) => OnboardingScreen(
                      onFinished: () async {
                        if (navigator.canPop()) navigator.pop();
                      },
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => confirmLogout(context),
            icon: const Icon(Icons.logout),
            label: Text(s.logOut),
          ),
          const SizedBox(height: 24),
          Text(s.language, style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          SegmentedButton<AppLanguage>(
            segments: [
              for (final language in AppLanguage.values)
                ButtonSegment(value: language, label: Text(language.label)),
            ],
            selected: {languageController.language},
            onSelectionChanged: (selection) => languageController.setLanguage(selection.first),
          ),
          const SizedBox(height: 8),
          Text(
            s.languageNote,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          Text(s.appearance, style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          SegmentedButton<ThemeMode>(
            segments: [
              ButtonSegment(value: ThemeMode.system, label: Text(s.themeSystem), icon: const Icon(Icons.brightness_auto)),
              ButtonSegment(value: ThemeMode.light, label: Text(s.themeLight), icon: const Icon(Icons.light_mode)),
              ButtonSegment(value: ThemeMode.dark, label: Text(s.themeDark), icon: const Icon(Icons.dark_mode)),
            ],
            selected: {themeController.mode},
            onSelectionChanged: (selection) => themeController.setMode(selection.first),
          ),
        ],
      ),
    );
  }
}
