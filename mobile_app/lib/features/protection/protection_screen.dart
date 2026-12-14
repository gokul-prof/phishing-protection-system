import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';
import 'android_protection_controller.dart';
import 'protection_models.dart';
import 'protection_widgets.dart';

/// Shows an honest pre-consent explanation before launching Android's VPN dialog.
Future<bool> confirmAndStartAndroidProtection(
  BuildContext context,
  AndroidProtectionController controller,
) async {
  if (!controller.status.hasVpnConsent) {
    final s = AppStrings.current;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.vpnConsentTitle),
        content: Text(s.vpnConsentBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.vpnConsentAllow),
          ),
        ],
      ),
    );
    if (agreed != true) return false;
  }
  return controller.startProtection();
}

/// Shared visual representation for Android VPN protection states.
(Color, IconData, String) androidVpnStateVisuals(
  AndroidVpnState state,
  AppStrings s,
  ThemeData theme,
) {
  return switch (state) {
    AndroidVpnState.active => (AppTheme.safe, Icons.shield, s.vpnStatusActive),
    AndroidVpnState.connecting => (AppTheme.warning, Icons.sync, s.vpnStatusConnecting),
    AndroidVpnState.error => (AppTheme.danger, Icons.error_outline, s.vpnStatusError),
    AndroidVpnState.stopped => (theme.colorScheme.outline, Icons.shield_outlined, s.vpnStatusStopped),
  };
}

class ProtectionScreen extends StatelessWidget {
  const ProtectionScreen({super.key});

  Future<void> _sync(BuildContext context, AndroidProtectionController c) async {
    final messenger = ScaffoldMessenger.of(context);
    final s = AppStrings.current;
    final ok = await c.syncThreatList();
    if (ok) {
      messenger.showSnackBar(SnackBar(content: Text(s.syncSuccess)));
    } else if (c.error != null) {
      messenger.showSnackBar(SnackBar(content: Text(c.error!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.s;
    final c = context.watch<AndroidProtectionController>();
    final st = c.status;

    if (!st.supported) {
      return Scaffold(
        appBar: AppBar(title: Text(s.androidProtectionTitle)),
        body: EmptyState(
          icon: Icons.phonelink_lock,
          title: s.androidProtectionTitle,
          message: s.vpnUnsupported,
        ),
      );
    }

    final (color, icon, label) = androidVpnStateVisuals(st.state, s, theme);

    return Scaffold(
      appBar: AppBar(title: Text(s.androidProtectionTitle)),
      body: RefreshIndicator(
        onRefresh: c.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Card(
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
                      ],
                    ),
                    if (st.lastError != null && st.state == AndroidVpnState.error) ...[
                      const SizedBox(height: 8),
                      Text(st.lastError!, style: TextStyle(color: theme.colorScheme.error)),
                    ],
                    if (c.error != null) ...[
                      const SizedBox(height: 8),
                      Text(c.error!, style: TextStyle(color: theme.colorScheme.error)),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: st.isActive || st.isConnecting
                          ? OutlinedButton.icon(
                              onPressed: c.busy ? null : c.stopProtection,
                              icon: const Icon(Icons.stop_circle_outlined),
                              label: Text(s.stopProtection),
                            )
                          : FilledButton.icon(
                              onPressed: c.busy ? null : () => confirmAndStartAndroidProtection(context, c),
                              icon: c.busy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.shield),
                              label: Text(s.startProtection),
                            ),
                    ),
                  ],
                ),
              ),
            ),
            if (!st.hasNotificationPermission) ...[
              const SizedBox(height: 12),
              ProtectionWarningBanner(
                icon: Icons.notifications_off_outlined,
                title: s.alertsTitle,
                body: s.notifPermMissing,
              ),
            ],
            if (st.privateDnsActive) ...[
              const SizedBox(height: 12),
              ProtectionWarningBanner(
                icon: Icons.dns_outlined,
                title: s.privateDnsWarningTitle,
                body: s.privateDnsWarningBody(st.privateDnsServer),
              ),
            ],
            const SizedBox(height: 16),
            ProtectionCountersGrid(
              inspectedLabel: s.dnsQueriesChecked,
              inspectedCount: st.inspectedCount,
              blockedCount: st.blockedCount,
              warnedCount: st.warnedCount,
            ),
            const SizedBox(height: 16),
            ProtectionPreferencesCard(
              blockPhishing: st.blockPhishing,
              notifySuspicious: st.notifySuspicious,
              onBlockPhishingChanged: (v) => c.updatePreferences(blockPhishing: v),
              onNotifySuspiciousChanged: (v) => c.updatePreferences(notifySuspicious: v),
            ),
            const SizedBox(height: 12),
            ProtectionBlocklistCard(
              blocklistCount: st.blocklistCount,
              lastSyncMs: st.lastSyncMs,
              syncing: c.syncing,
              onSync: () => _sync(context, c),
            ),
            const SizedBox(height: 12),
            ProtectionScopeCard(
              title: s.protectionScopeTitle,
              body: s.protectionScopeBody,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(s.protectionHistoryTitle, style: theme.textTheme.titleMedium),
                ),
                if (c.history.isNotEmpty)
                  TextButton.icon(
                    onPressed: c.clearHistory,
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: Text(s.clearHistory),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (c.history.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  s.noProtectionEvents,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              )
            else
              for (final event in c.history) ProtectionEventTile(event: event),
          ],
        ),
      ),
    );
  }
}
