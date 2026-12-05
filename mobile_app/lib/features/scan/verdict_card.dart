import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import 'detect_result.dart';

class VerdictCard extends StatelessWidget {
  const VerdictCard({super.key, required this.result, this.onReportSafe});

  final DetectResult result;
  final VoidCallback? onReportSafe;

  (Color, IconData, String, String) _style() => switch (result.verdict) {
        Verdict.phishing => (
            AppTheme.danger,
            Icons.gpp_bad,
            'Dangerous: possible phishing',
            'Do not open this link and do not enter any password, card or personal details.',
          ),
        Verdict.suspicious => (
            AppTheme.warning,
            Icons.warning_amber_rounded,
            'Suspicious link',
            'Be careful. Open the service from its official app or a bookmark you trust instead of this link.',
          ),
        Verdict.legitimate => (
            AppTheme.safe,
            Icons.verified_user,
            'No warning signs found',
            'This is not a guarantee of safety. Always check the address before entering sensitive data.',
          ),
      };

  String _reasonText() {
    if (result.reason == 'ML model') return 'Analysis of the link text';
    if (result.reason.startsWith('Reviewed by admin')) {
      return 'Reviewed by our team: reported safe';
    }
    if (result.reason.contains('allowlist')) return 'Well-known website';
    return result.reason;
  }

  bool get _showScore => result.reason == 'ML model' && result.riskScore != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (color, icon, title, advice) = _style();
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
            Text('Website', style: theme.textTheme.labelMedium),
            SelectableText(result.host, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 12),
            Text('How we decided', style: theme.textTheme.labelMedium),
            Text(_reasonText(), style: theme.textTheme.bodyMedium),
            if (_showScore) ...[
              const SizedBox(height: 12),
              Text(
                'Risk score: ${result.riskScore!.toStringAsFixed(2)}',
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
              result.disclaimer,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (canReport) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onReportSafe,
                icon: const Icon(Icons.flag_outlined),
                label: const Text('This is a safe site (report)'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
