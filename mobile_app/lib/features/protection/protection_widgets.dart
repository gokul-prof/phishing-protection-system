import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../core/i18n/i18n_extension.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/time_format.dart';
import '../../shared/widgets/stat_tile.dart';
import '../alerts/alerts_controller.dart';
import '../history/history_controller.dart';
import '../home/home_controller.dart';
import '../scan/scan_screen.dart';
import 'protection_models.dart';

/// Pushes [screen] onto the root Navigator while preserving available MainShell controllers.
Future<T?> pushWithMainControllers<T>(
  BuildContext context,
  Widget screen, {
  List<SingleChildWidget> extra = const [],
}) {
  final alerts = Provider.of<AlertsController?>(context, listen: false);
  final history = Provider.of<HistoryController?>(context, listen: false);
  final home = Provider.of<HomeController?>(context, listen: false);
  final providers = <SingleChildWidget>[
    ...extra,
    if (alerts != null) ChangeNotifierProvider.value(value: alerts),
    if (history != null) ChangeNotifierProvider.value(value: history),
    if (home != null) ChangeNotifierProvider.value(value: home),
  ];
  return Navigator.of(context).push<T>(
    MaterialPageRoute(
      builder: (_) => providers.isEmpty
          ? screen
          : MultiProvider(providers: providers, child: screen),
    ),
  );
}

class ProtectionWarningBanner extends StatelessWidget {
  const ProtectionWarningBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: theme.colorScheme.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    body,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProtectionCountersGrid extends StatelessWidget {
  const ProtectionCountersGrid({
    super.key,
    required this.inspectedLabel,
    required this.inspectedCount,
    required this.blockedCount,
    required this.warnedCount,
  });

  final String inspectedLabel;
  final int inspectedCount;
  final int blockedCount;
  final int warnedCount;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return LayoutBuilder(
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
          itemCount: 3,
          itemBuilder: (context, index) {
            final tiles = [
              StatTile(label: inspectedLabel, value: inspectedCount, icon: Icons.dns),
              StatTile(label: s.domainsBlocked, value: blockedCount, icon: Icons.gpp_bad, color: AppTheme.danger),
              StatTile(label: s.suspiciousWarned, value: warnedCount, icon: Icons.warning_amber_rounded, color: AppTheme.warning),
            ];
            return tiles[index];
          },
        );
      },
    );
  }
}

class ProtectionPreferencesCard extends StatelessWidget {
  const ProtectionPreferencesCard({
    super.key,
    required this.blockPhishing,
    required this.notifySuspicious,
    required this.onBlockPhishingChanged,
    required this.onNotifySuspiciousChanged,
  });

  final bool blockPhishing;
  final bool notifySuspicious;
  final ValueChanged<bool> onBlockPhishingChanged;
  final ValueChanged<bool> onNotifySuspiciousChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Card(
      child: Column(
        children: [
          SwitchListTile(
            title: Text(s.blockPhishingLabel),
            value: blockPhishing,
            onChanged: onBlockPhishingChanged,
          ),
          const Divider(height: 1),
          SwitchListTile(
            title: Text(s.notifySuspiciousLabel),
            value: notifySuspicious,
            onChanged: onNotifySuspiciousChanged,
          ),
        ],
      ),
    );
  }
}

class ProtectionBlocklistCard extends StatelessWidget {
  const ProtectionBlocklistCard({
    super.key,
    required this.blocklistCount,
    required this.lastSyncMs,
    required this.syncing,
    required this.onSync,
  });

  final int blocklistCount;
  final int lastSyncMs;
  final bool syncing;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.s;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.threatFeedTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(s.cachedDomainsCount(blocklistCount), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text(
              s.lastSyncedLabel(
                lastSyncMs > 0
                    ? formatDateTime(DateTime.fromMillisecondsSinceEpoch(lastSyncMs))
                    : s.neverSynced,
              ),
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: syncing ? null : onSync,
              icon: syncing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
              label: Text(syncing ? s.syncingNow : s.syncNow),
            ),
          ],
        ),
      ),
    );
  }
}

class ProtectionScopeCard extends StatelessWidget {
  const ProtectionScopeCard({
    super.key,
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class ProtectionEventTile extends StatelessWidget {
  const ProtectionEventTile({super.key, required this.event});

  final ProtectionHistoryEvent event;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final color = event.isBlocked ? AppTheme.danger : AppTheme.warning;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(
            event.isBlocked ? Icons.gpp_bad : Icons.warning_amber_rounded,
            color: color,
          ),
        ),
        title: Text(event.domain, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${event.isBlocked ? s.actionBlocked : s.actionWarned} · ${event.reason}\n${timeAgo(event.timestamp)}',
        ),
        isThreeLine: true,
        trailing: TextButton(
          onPressed: () => pushWithMainControllers(
            context,
            ScanScreen(initialUrl: 'https://${event.domain}'),
          ),
          child: Text(s.checkFullUrl),
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = active ? AppTheme.safe : theme.colorScheme.outline;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
