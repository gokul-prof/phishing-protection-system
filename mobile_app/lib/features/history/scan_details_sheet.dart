import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../shared/time_format.dart';
import '../scan/verdict_style.dart';
import 'history_controller.dart';
import 'scan_item.dart';

/// Sheet Navigator overlay-la open aagum, adhunaala controller-a parameter-aa kodukkanum.
Future<void> showScanDetails(
  BuildContext context,
  ScanItem item,
  HistoryController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ScanDetails(item: item, controller: controller),
  );
}

class _ScanDetails extends StatelessWidget {
  const _ScanDetails({required this.item, required this.controller});

  final ScanItem item;
  final HistoryController controller;

  String _reasonText() {
    if (item.reason == 'ML model') return 'Analysis of the link text';
    if (item.reason.startsWith('Reviewed by admin')) {
      return 'Reviewed by our team: reported safe';
    }
    if (item.reason.contains('allowlist')) return 'Well-known website';
    return item.reason;
  }

  Future<void> _delete(BuildContext context) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this scan?'),
        content: const Text('It will be removed from your history.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await controller.delete(item.scanId);
      navigator.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Scan deleted')));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = verdictColor(item.verdict);
    final showScore = item.reason == 'ML model' && item.riskScore != null;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(verdictIcon(item.verdict), color: color, size: 32),
                const SizedBox(width: 12),
                Text(
                  verdictLabel(item.verdict),
                  style: theme.textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Website', style: theme.textTheme.labelMedium),
            SelectableText(item.host, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            Text('Link (query part not stored)', style: theme.textTheme.labelMedium),
            SelectableText(item.url, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            Text('How we decided', style: theme.textTheme.labelMedium),
            Text(_reasonText(), style: theme.textTheme.bodyMedium),
            if (showScore) ...[
              const SizedBox(height: 12),
              Text('Risk score', style: theme.textTheme.labelMedium),
              Text(item.riskScore!.toStringAsFixed(2), style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 12),
            Text('Checked', style: theme.textTheme.labelMedium),
            Text(formatDateTime(item.createdAt), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _delete(context),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
