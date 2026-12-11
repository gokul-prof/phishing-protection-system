import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/i18n/app_strings.dart';
import 'package:mobile_app/core/i18n/language_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('same key gives different text in each language', () {
    final en = AppStrings(AppLanguage.english);
    final ta = AppStrings(AppLanguage.tamil);
    final tg = AppStrings(AppLanguage.tanglish);
    expect(en.logIn, 'Log in');
    expect(ta.logIn, isNot(en.logIn));
    expect(RegExp(r'[\u0B80-\u0BFF]').hasMatch(ta.logIn), isTrue);
    expect(tg.noAccountRegister, contains('Register'));
  });

  test('parameters are filled in every language', () {
    for (final lang in AppLanguage.values) {
      final s = AppStrings(lang);
      expect(s.helloUser('Ravi'), contains('Ravi'));
      expect(s.alertPhishingMsg('bad.xyz'), contains('bad.xyz'));
      expect(s.alertSuspiciousMsg('odd.xyz'), contains('odd.xyz'));
      expect(s.minAgo(5), contains('5'));
      expect(s.removeDeviceBody('My phone'), contains('My phone'));
      expect(s.errGeneric(500), contains('500'));
    }
  });

  test('language is saved and restored', () async {
    SharedPreferences.setMockInitialValues({});
    final first = LanguageController();
    await first.setLanguage(AppLanguage.tamil);
    expect(AppStrings.current.lang, AppLanguage.tamil);

    final second = LanguageController();
    await second.load();
    expect(second.language, AppLanguage.tamil);
    expect(second.strings.lang, AppLanguage.tamil);
  });

  test('unknown saved value falls back to English', () async {
    SharedPreferences.setMockInitialValues({'language': 'klingon'});
    final controller = LanguageController();
    await controller.load();
    expect(controller.language, AppLanguage.english);
  });
}
