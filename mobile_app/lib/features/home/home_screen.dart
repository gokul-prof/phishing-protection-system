import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/i18n_extension.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/stat_tile.dart';
import '../auth/auth_controller.dart';
import '../protection/android_protection_controller.dart';
import '../protection/ios_protection_controller.dart';
import '../protection/ios_protection_screen.dart';
import '../protection/protection_screen.dart';
import '../protection/protection_widgets.dart';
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
    final s = context.s;
    final user = context.watch<AuthController>().user;
    final c = context.watch<HomeController>();
    final android = context.watch<AndroidProtectionController>();
    final ios = context.watch<IosProtectionController>();
    final protection = c.protection;
    final stats = c.stats;

    return Scaffold(
      appBar: AppBar(title: Text(s.navHome)),
      body: RefreshIndicator(
        onRefresh: () => Future.wait([c.refresh(), android.refresh(), ios.refresh()]),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (user != null) ...[
              Text(s.helloUser(user.fullName), style: theme.textTheme.headlineSmall),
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
                      TextButton(onPressed: c.refresh, child: Text(s.retry)),
                    ],
                  ),
                ),
              ),
            if (android.status.supported) ...[
              _AndroidProtectionCard(
                controller: android,
                deviceCount: protection?.deviceCount,
              ),
              const SizedBox(height: 16),
            ] else if (ios.status.supported) ...[
              _IosProtectionCard(
                controller: ios,
                deviceCount: protection?.deviceCount,
              ),
              const SizedBox(height: 16),
            ] else if (protection != null) ...[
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
                            child: Text(s.protectionPreference, style: theme.textTheme.titleMedium),
                          ),
                          Switch(
                            value: protection.enabled,
                            onChanged: c.busy ? null : (v) => _toggle(context, c, v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        protection.enabled ? s.prefOn : s.prefOff,
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.protectionNote,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          StatusPill(
                            label: '${s.blockPhishingLabel}: ${protection.blockPhishing ? s.enabledWord : s.disabledWord}',
                            active: protection.blockPhishing,
                          ),
                          StatusPill(
                            label: '${s.notifySuspiciousLabel}: ${protection.notifySuspicious ? s.enabledWord : s.disabledWord}',
                            active: protection.notifySuspicious,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(s.devicesOnAccount(protection.deviceCount), style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (stats != null) ...[
              Text(s.yourActivity, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 600 ? 3 : 2;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: 92,
                    ),
                    itemCount: 6,
                    itemBuilder: (context, index) {
                      final tiles = [
                        StatTile(label: s.linksChecked, value: stats.totalScans, icon: Icons.link),
                        StatTile(label: s.dangerous, value: stats.phishing, icon: Icons.gpp_bad, color: AppTheme.danger),
                        StatTile(label: s.suspicious, value: stats.suspicious, icon: Icons.warning_amber_rounded, color: AppTheme.warning),
                        StatTile(label: s.safe, value: stats.legitimate, icon: Icons.verified_user, color: AppTheme.safe),
                        StatTile(label: s.last7Days, value: stats.last7Days, icon: Icons.date_range),
                        StatTile(label: s.unreadAlerts, value: stats.unreadAlerts, icon: Icons.notifications_outlined),
                      ];
                      return tiles[index];
                    },
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AndroidProtectionCard extends StatelessWidget {
  const _AndroidProtectionCard({required this.controller, this.deviceCount});

  final AndroidProtectionController controller;
  final int? deviceCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.s;
    final st = controller.status;
    final (color, icon, label) = androidVpnStateVisuals(st.state, s, theme);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 40, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.androidProtectionTitle, style: theme.textTheme.titleMedium),
                      Text(
                        label,
                        style: theme.textTheme.labelLarge?.copyWith(color: color, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: st.isActive || st.isConnecting,
                  onChanged: controller.busy
                      ? null
                      : (v) async {
                          if (v) {
                            await confirmAndStartAndroidProtection(context, controller);
                          } else {
                            await controller.stopProtection();
                          }
                        },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${s.dnsQueriesChecked}: ${st.inspectedCount} · ${s.domainsBlocked}: ${st.blockedCount} · ${s.suspiciousWarned}: ${st.warnedCount}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusPill(
                  label: '${s.blockPhishingLabel}: ${st.blockPhishing ? s.enabledWord : s.disabledWord}',
                  active: st.blockPhishing,
                ),
                StatusPill(
                  label: '${s.notifySuspiciousLabel}: ${st.notifySuspicious ? s.enabledWord : s.disabledWord}',
                  active: st.notifySuspicious,
                ),
              ],
            ),
            if (deviceCount != null) ...[
              const SizedBox(height: 8),
              Text(s.devicesOnAccount(deviceCount!), style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => pushWithMainControllers(
                  context,
                  const ProtectionScreen(),
                  extra: [ChangeNotifierProvider.value(value: controller)],
                ),
                icon: const Icon(Icons.tune),
                label: Text(s.openProtectionDetails),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IosProtectionCard extends StatelessWidget {
  const _IosProtectionCard({required this.controller, this.deviceCount});

  final IosProtectionController controller;
  final int? deviceCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.s;
    final st = controller.status;
    final color = st.enabled ? AppTheme.safe : theme.colorScheme.outline;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(st.enabled ? Icons.shield : Icons.shield_outlined, size: 40, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.iosProtectionTitle, style: theme.textTheme.titleMedium),
                      Text(
                        st.enabled ? s.iosStatusActive : s.iosStatusPaused,
                        style: theme.textTheme.labelLarge?.copyWith(color: color, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: st.enabled,
                  onChanged: controller.busy ? null : controller.setEnabled,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${s.safariChecked}: ${st.inspectedCount} · ${s.domainsBlocked}: ${st.blockedCount} · ${s.suspiciousWarned}: ${st.warnedCount}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusPill(
                  label: st.contentBlockerEnabled ? s.contentBlockerEnabled : s.contentBlockerDisabled,
                  active: st.contentBlockerEnabled,
                ),
                StatusPill(
                  label: '${s.blockPhishingLabel}: ${st.blockPhishing ? s.enabledWord : s.disabledWord}',
                  active: st.blockPhishing,
                ),
              ],
            ),
            if (deviceCount != null) ...[
              const SizedBox(height: 8),
              Text(s.devicesOnAccount(deviceCount!), style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => pushWithMainControllers(
                  context,
                  const IosProtectionScreen(),
                  extra: [ChangeNotifierProvider.value(value: controller)],
                ),
                icon: const Icon(Icons.tune),
                label: Text(s.openProtectionDetails),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
