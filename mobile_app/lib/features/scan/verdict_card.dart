import 'package:material_ui/material_ui.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import 'detect_result.dart';
import 'verdict_style.dart';
import 'voice_alert_bridge.dart';
import '../reports/report_button.dart';

class VerdictCard extends StatelessWidget {
  const VerdictCard({super.key, required this.result, this.onReportSafe});

  final DetectResult result;
  final VoidCallback? onReportSafe;

  String _title(AppStrings s) => switch (result.verdict) {
        Verdict.phishing => s.verdictPhishingTitle,
        Verdict.suspicious => s.verdictSuspiciousTitle,
        Verdict.legitimate => s.verdictSafeTitle,
      };

  bool get _showScore => result.reason == 'ML model' && result.riskScore != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.s;
    final color = verdictColor(result.verdict);
    final icon = verdictIcon(result.verdict);
    final title = _title(s);
    final advice = verdictAdvice(result.verdict, s);
    final canReport = onReportSafe != null && result.verdict != Verdict.legitimate;

    return Card(
      color: color.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 36, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (result.verdict != Verdict.legitimate)
                  IconButton(
                    tooltip: 'Voice alert',
                    icon: Icon(Icons.volume_up_outlined, color: color),
                    onPressed: () => VoiceAlertBridge.speak(
                      '${result.verdict == Verdict.phishing ? "Danger" : "Caution"}! ${result.host}. $advice',
                    ),
                  ),
              ],
            ),
            if (result.isDuplicate) ...[
              const SizedBox(height: 8),
              Chip(
                avatar: const Icon(Icons.history, size: 16),
                label: const Text('Duplicate URL — checked previously'),
              ),
            ],
            const SizedBox(height: 12),
            Text(s.website, style: theme.textTheme.labelMedium),
            SelectableText(result.host, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            Text(s.howDecided, style: theme.textTheme.labelMedium),
            Text(verdictReasonText(result.reason, s), style: theme.textTheme.bodyMedium),
            if (_showScore) ...[
              const SizedBox(height: 12),
              Text(
                s.riskScore(result.riskScore!.toStringAsFixed(2)),
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: result.riskScore!.clamp(0.0, 1.0),
                color: color,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
            const SizedBox(height: 12),
            Text(advice, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            Text(
              s.disclaimer,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (result.scanId != null) ...[
              const SizedBox(height: 8),
              ReportButton(scanId: result.scanId!),
            ],
            if (canReport) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onReportSafe,
                icon: const Icon(Icons.flag_outlined),
                label: Text(s.reportSafeButton),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
