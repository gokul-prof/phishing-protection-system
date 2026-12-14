import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mobile_app/core/i18n/app_strings.dart';
import 'package:mobile_app/core/i18n/language_controller.dart';
import 'package:mobile_app/core/network/api_client.dart';
import 'package:mobile_app/core/storage/token_storage.dart';
import 'package:mobile_app/features/auth/auth_controller.dart';
import 'package:mobile_app/features/auth/auth_repository.dart';
import 'package:mobile_app/features/auth/profile_screen.dart';
import 'package:mobile_app/features/auth/user_profile.dart';
import 'package:mobile_app/features/onboarding/onboarding_controller.dart';
import 'package:mobile_app/features/onboarding/onboarding_screen.dart';
import 'package:mobile_app/features/reports/report_button.dart';
import 'package:mobile_app/features/scan/detect_result.dart';
import 'package:mobile_app/features/scan/verdict_card.dart';

Widget _wrapWithApp(Widget child, {LanguageController? language, AuthController? auth}) {
  final lang = language ?? LanguageController();
  final api = ApiClient(TokenStorage());
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: lang),
      if (auth != null) ChangeNotifierProvider.value(value: auth),
      Provider.value(value: api),
    ],
    child: MaterialApp(home: child),
  );
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this._profile) : super(ApiClient(TokenStorage()), TokenStorage());

  final UserProfile _profile;

  @override
  Future<bool> hasToken() async => true;

  @override
  Future<UserProfile> profile() async => _profile;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('OnboardingController persists completion', () async {
    SharedPreferences.setMockInitialValues({});
    final first = OnboardingController();
    await first.load();
    expect(first.completed, isFalse);

    await first.complete();
    expect(first.completed, isTrue);

    final second = OnboardingController();
    await second.load();
    expect(second.completed, isTrue);
  });

  testWidgets('OnboardingScreen advances through slides and calls onFinished', (tester) async {
    var finished = false;
    final s = AppStrings(AppLanguage.english);
    await tester.pumpWidget(
      _wrapWithApp(
        OnboardingScreen(
          onFinished: () async {
            finished = true;
          },
        ),
      ),
    );

    expect(find.text(s.onboardingTitle1), findsOneWidget);
    await tester.tap(find.text(s.onboardingNext));
    await tester.pumpAndSettle();

    expect(find.text(s.onboardingTitle2), findsOneWidget);
    await tester.tap(find.text(s.onboardingNext));
    await tester.pumpAndSettle();

    expect(find.text(s.onboardingTitle3), findsOneWidget);
    await tester.tap(find.text(s.onboardingGetStarted));
    await tester.pumpAndSettle();

    expect(finished, isTrue);
  });

  testWidgets('OnboardingScreen skip completes immediately', (tester) async {
    var finished = false;
    final s = AppStrings(AppLanguage.english);
    await tester.pumpWidget(
      _wrapWithApp(
        OnboardingScreen(
          onFinished: () async {
            finished = true;
          },
        ),
      ),
    );

    await tester.tap(find.text(s.onboardingSkip));
    await tester.pumpAndSettle();
    expect(finished, isTrue);
  });

  testWidgets('VerdictCard shows PDF report button and report-safe for phishing', (tester) async {
    var reported = false;
    const result = DetectResult(
      url: 'https://bad-login.example',
      host: 'bad-login.example',
      verdict: Verdict.phishing,
      riskScore: 0.92,
      reason: 'ML model',
      modelName: 'xgb-v1',
      disclaimer: 'Estimate only',
      scanId: 'scan12345678',
    );

    await tester.pumpWidget(
      _wrapWithApp(
        Scaffold(
          body: SingleChildScrollView(
            child: VerdictCard(
              result: result,
              onReportSafe: () => reported = true,
            ),
          ),
        ),
      ),
    );

    final s = AppStrings(AppLanguage.english);
    expect(find.text(s.verdictPhishingTitle), findsOneWidget);
    expect(find.text('bad-login.example'), findsOneWidget);
    expect(find.byType(ReportButton), findsOneWidget);
    expect(find.text(s.riskScore('0.92')), findsOneWidget);

    await tester.tap(find.text(s.reportSafeButton));
    expect(reported, isTrue);
  });

  testWidgets('ProfileScreen shows user profile details and initials', (tester) async {
    final auth = AuthController(
      _FakeAuthRepository(
        const UserProfile(
          id: 42,
          email: 'anita@example.com',
          fullName: 'Anita Krishnan',
          role: 'admin',
        ),
      ),
    );
    await auth.restoreSession();

    await tester.pumpWidget(_wrapWithApp(const ProfileScreen(), auth: auth));
    await tester.pump();

    expect(find.text('AK'), findsOneWidget);
    expect(find.text('Anita Krishnan'), findsOneWidget);
    expect(find.text('anita@example.com'), findsOneWidget);
    expect(find.text('#42'), findsOneWidget);
    expect(find.text(AppStrings(AppLanguage.english).roleAdmin), findsOneWidget);
  });

  test('New onboarding and profile strings are localized in all 3 languages', () {
    for (final lang in AppLanguage.values) {
      final s = AppStrings(lang);
      expect(s.onboardingTitle1, isNotEmpty);
      expect(s.onboardingBody3, isNotEmpty);
      expect(s.profileTitle, isNotEmpty);
      expect(s.blockPhishingLabel, isNotEmpty);
      expect(s.reportInvalidPdf, isNotEmpty);
    }
    final ta = AppStrings(AppLanguage.tamil);
    expect(RegExp(r'[\u0B80-\u0BFF]').hasMatch(ta.onboardingTitle1), isTrue);
    expect(RegExp(r'[\u0B80-\u0BFF]').hasMatch(ta.profileTitle), isTrue);
  });
}
