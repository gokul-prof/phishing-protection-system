import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/stat_tile.dart';
import '../auth/auth_controller.dart';
import 'home_controller.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _toggle(BuildContext context, HomeController c, bool value) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await c.setProtection(value);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<AuthController>().user;
    final c = context.watch<HomeController>();
    final protection = c.protection;
    final stats = c.stats;

    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: RefreshIndicator(
        onRefresh: c.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (user != null) ...[
              Text('Hello, ${user.fullName}', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 16),
            ],
            if (c.loading && protection == null && stats == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (c.error != null)
              Card(
                color: theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.cloud_off, color: theme.colorScheme.onErrorContainer),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          c.error!,
                          style: TextStyle(color: theme.colorScheme.onErrorContainer),
                        ),
                      ),
                      TextButton(onPressed: c.refresh, child: const Text('Retry')),
                    ],
                  ),
                ),
              ),
            if (protection != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            protection.enabled ? Icons.shield : Icons.shield_outlined,
                            size: 40,
                            color: protection.enabled ? AppTheme.safe : theme.colorScheme.outline,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text('Protection preference', style: theme.textTheme.titleMedium),
                          ),
                          Switch(
                            value: protection.enabled,
                            onChanged: c.busy ? null : (v) => _toggle(context, c, v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        protection.enabled ? 'Preference: ON' : 'Preference: OFF',
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'This saves your choice on your account. Automatic protection on this phone '
                        'is not active yet. It will be added in a later update.',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Devices on your account: ${protection.deviceCount}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (stats != null) ...[
              Text('Your activity', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.2,
                children: [
                  StatTile(label: 'Links checked', value: stats.totalScans, icon: Icons.link),
                  StatTile(label: 'Dangerous', value: stats.phishing, icon: Icons.gpp_bad, color: AppTheme.danger),
                  StatTile(label: 'Suspicious', value: stats.suspicious, icon: Icons.warning_amber_rounded, color: AppTheme.warning),
                  StatTile(label: 'Safe', value: stats.legitimate, icon: Icons.verified_user, color: AppTheme.safe),
                  StatTile(label: 'Last 7 days', value: stats.last7Days, icon: Icons.date_range),
                  StatTile(label: 'Unread alerts', value: stats.unreadAlerts, icon: Icons.notifications_outlined),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
