import 'package:material_ui/material_ui.dart';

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

String verdictLabel(Verdict verdict) => switch (verdict) {
      Verdict.phishing => 'Dangerous',
      Verdict.suspicious => 'Suspicious',
      Verdict.legitimate => 'Safe',
    };
