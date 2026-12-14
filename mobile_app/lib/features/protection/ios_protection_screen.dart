import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/empty_state.dart';
import 'ios_protection_controller.dart';
import 'protection_widgets.dart';

class IosProtectionScreen extends StatelessWidget {
  const IosProtectionScreen({super.key});

  Future<void> _sync(BuildContext context, IosProtectionController c) async {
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
    final c = context.watch<IosProtectionController>();
    final st = c.status;

    if (!st.supported) {
      return Scaffold(
        appBar: AppBar(title: Text(s.iosProtectionTitle)),
        body: EmptyState(
          icon: Icons.web_asset_off,
          title: s.iosProtectionTitle,
          message: s.iosUnsupported,
        ),
      );
    }

    final statusColor = st.enabled ? AppTheme.safe : theme.colorScheme.outline;

    return Scaffold(
      appBar: AppBar(title: Text(s.iosProtectionTitle)),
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
                        Icon(
                          st.enabled ? Icons.shield : Icons.shield_outlined,
                          size: 40,
                          color: statusColor,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.iosProtectionTitle, style: theme.textTheme.titleMedium),
                              Text(
                                st.enabled ? s.iosStatusActive : s.iosStatusPaused,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: statusColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: st.enabled,
                          onChanged: c.busy ? null : c.setEnabled,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    StatusPill(
                      label: st.contentBlockerEnabled
                          ? s.contentBlockerEnabled
                          : s.contentBlockerDisabled,
                      active: st.contentBlockerEnabled,
                    ),
                    if (c.error != null) ...[
                      const SizedBox(height: 8),
                      Text(c.error!, style: TextStyle(color: theme.colorScheme.error)),
                    ],
                  ],
                ),
              ),
            ),
            if (!st.contentBlockerEnabled) ...[
              const SizedBox(height: 12),
              ProtectionWarningBanner(
                icon: Icons.extension_outlined,
                title: s.iosEnableStepsTitle,
                body: s.iosEnableStepsBody,
              ),
            ],
            if (!st.hasNotificationPermission) ...[
              const SizedBox(height: 12),
              ProtectionWarningBanner(
                icon: Icons.notifications_off_outlined,
                title: s.alertsTitle,
                body: s.notifPermMissing,
              ),
            ],
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.iosEnableStepsTitle, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Text(s.iosEnableStepsBody, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: c.openSettings,
                      icon: const Icon(Icons.settings_outlined),
                      label: Text(s.openIosSettings),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            ProtectionCountersGrid(
              inspectedLabel: s.safariChecked,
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
              title: s.iosPlatformLimitsTitle,
              body: s.iosPlatformLimitsBody,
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
