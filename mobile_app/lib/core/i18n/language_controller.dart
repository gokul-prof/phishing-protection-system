import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_strings.dart';

class LanguageController extends ChangeNotifier {
  static const String _key = 'language';

  AppLanguage _language = AppLanguage.english;
  AppStrings _strings = AppStrings(AppLanguage.english);

  AppLanguage get language => _language;
  AppStrings get strings => _strings;

  void _apply(AppLanguage language) {
    _language = language;
    _strings = AppStrings(language);
    AppStrings.current = _strings; // ApiClient/controllers-kaaga
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    final language = AppLanguage.values.firstWhere(
      (l) => l.name == saved,
      orElse: () => AppLanguage.english,
    );
    _apply(language);
  }

  Future<void> setLanguage(AppLanguage language) async {
    _apply(language);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, language.name);
  }
}
