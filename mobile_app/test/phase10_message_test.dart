import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/scan/detect_result.dart';
import 'package:mobile_app/features/scan/voice_alert_bridge.dart';

void main() {
  test('DetectResult parses duplicate URL flag cleanly', () {
    final res = DetectResult.fromJson({
      'url': 'https://evil-test.xyz/login',
      'host': 'evil-test.xyz',
      'verdict': 'phishing',
      'risk_score': 0.94,
      'reason': 'ML model',
      'model_name': 'XGBoost',
      'disclaimer': 'Estimate only',
      'scan_id': '0123456789abcdef0123456789abcdef',
      'is_duplicate': true,
    });

    expect(res.verdict, Verdict.phishing);
    expect(res.isDuplicate, isTrue);
  });

  test('MessageAnalyzeResult parses SMS links, cues, and emergency flag', () {
    final msg = MessageAnalyzeResult.fromJson({
      'channel': 'sms',
      'extracted_urls_count': 1,
      'overall_verdict': 'phishing',
      'emergency_alert': true,
      'social_engineering_cues': ['Requests OTP / verification code'],
      'links': [
        {
          'url': 'http://hdfc-kyc-verify.xyz',
          'host': 'hdfc-kyc-verify.xyz',
          'verdict': 'phishing',
          'risk_score': 0.96,
          'reason': 'ML model',
          'is_duplicate': false,
        },
      ],
      'safety_explanation': 'Detected dangerous phishing link inside SMS message.',
      'voice_alert_text': 'Emergency warning!',
    });

    expect(msg.emergencyAlert, isTrue);
    expect(msg.cues, contains('Requests OTP / verification code'));
    expect(msg.links.single.host, 'hdfc-kyc-verify.xyz');
  });

  test('VoiceAlertBridge handles test environment without throwing', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await VoiceAlertBridge.speak('Security test alert');
  });
}
