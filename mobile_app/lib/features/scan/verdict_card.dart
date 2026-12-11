import 'package:material_ui/material_ui.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import '../../core/theme/app_theme.dart';
import 'detect_result.dart';

class VerdictCard extends StatelessWidget {
  const VerdictCard({super.key, required this.result, this.onReportSafe});

  final DetectResult result;
  final VoidCallback? onReportSafe;

  (Color, IconData, String, String) _style(AppStrings s) => switch (result.verdict) {
        Verdict.phishing => (
            AppTheme.danger,
            Icons.gpp_bad,
            s.verdictPhishingTitle,
            s.advicePhishing,
          ),
        Verdict.suspicious => (
            AppTheme.warning,
            Icons.warning_amber_rounded,
            s.verdictSuspiciousTitle,
            s.adviceSuspicious,
          ),
        Verdict.legitimate => (
            AppTheme.safe,
            Icons.verified_user,
            s.verdictSafeTitle,
            s.adviceSafe,
          ),
      };

  String _reasonText(AppStrings s) {
    if (result.reason == 'ML model') return s.reasonModel;
    if (result.reason.startsWith('Reviewed by admin')) return s.reasonAdmin;
    if (result.reason.contains('allowlist')) return s.reasonAllowlist;
    return result.reason;
  }

  bool get _showScore => result.reason == 'ML model' && result.riskScore != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.s;
    final (color, icon, title, advice) = _style(s);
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
              ],
            ),
            const SizedBox(height: 12),
            Text(s.website, style: theme.textTheme.labelMedium),
            SelectableText(result.host, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            Text(s.howDecided, style: theme.textTheme.labelMedium),
            Text(_reasonText(s), style: theme.textTheme.bodyMedium),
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
