import 'package:material_ui/material_ui.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import 'detect_result.dart';

Color verdictColor(Verdict verdict) => switch (verdict) {
      Verdict.phishing => AppTheme.danger,
      Verdict.suspicious => AppTheme.warning,
      Verdict.legitimate => AppTheme.safe,
    };

IconData verdictIcon(Verdict verdict) => switch (verdict) {
      Verdict.phishing => Icons.gpp_bad,
      Verdict.suspicious => Icons.warning_amber_rounded,
      Verdict.legitimate => Icons.verified_user,
    };

String verdictLabel(Verdict verdict) {
  final s = AppStrings.current;
  return switch (verdict) {
    Verdict.phishing => s.dangerous,
    Verdict.suspicious => s.suspicious,
    Verdict.legitimate => s.safe,
  };
}

String verdictAdvice(Verdict verdict, AppStrings s) => switch (verdict) {
      Verdict.phishing => s.advicePhishing,
      Verdict.suspicious => s.adviceSuspicious,
      Verdict.legitimate => s.adviceSafe,
    };

String verdictReasonText(String reason, AppStrings s) {
  if (reason == 'ML model') return s.reasonModel;
  if (reason.startsWith('Reviewed by admin')) return s.reasonAdmin;
  if (reason.contains('allowlist')) return s.reasonAllowlist;
  return reason;
}
