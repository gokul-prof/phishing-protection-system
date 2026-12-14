import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import '../../core/network/api_client.dart';
import '../../shared/time_format.dart';
import '../reports/report_button.dart';
import '../scan/detect_result.dart';
import '../scan/false_positive_dialog.dart';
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

  Future<void> _delete(BuildContext context) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final s = AppStrings.current;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteScanTitle),
        content: Text(s.deleteScanBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(s.delete)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await controller.delete(item.scanId);
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(s.scanDeleted)));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.s;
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
            Text(s.website, style: theme.textTheme.labelMedium),
            SelectableText(item.host, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            Text(s.detailsLink, style: theme.textTheme.labelMedium),
            SelectableText(item.url, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            Text(s.howDecided, style: theme.textTheme.labelMedium),
            Text(verdictReasonText(item.reason, s), style: theme.textTheme.bodyMedium),
            if (showScore) ...[
              const SizedBox(height: 12),
              Text(s.riskScoreLabel, style: theme.textTheme.labelMedium),
              Text(item.riskScore!.toStringAsFixed(2), style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 12),
            Text(s.checkedAt, style: theme.textTheme.labelMedium),
            Text(formatDateTime(item.createdAt), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            Text(verdictAdvice(item.verdict, s), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8),
            Text(
              s.disclaimer,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ReportButton(scanId: item.scanId),
                if (item.verdict != Verdict.legitimate)
                  TextButton.icon(
                    onPressed: () => submitFalsePositiveReport(
                      context,
                      api: context.read<ApiClient>(),
                      scanId: item.scanId,
                    ),
                    icon: const Icon(Icons.flag_outlined),
                    label: Text(s.reportSafeButton),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _delete(context),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(s.delete),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(s.close),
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
