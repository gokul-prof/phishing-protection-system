import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App mudhal murai open aagumbodhu onboarding kaattalaamaa illayaa nu track pannum.
class OnboardingController extends ChangeNotifier {
  static const String _key = 'onboarding_completed';

  bool _completed = false;
  bool get completed => _completed;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _completed = prefs.getBool(_key) ?? false;
  }

  Future<void> complete() async {
    if (_completed) return;
    _completed = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }
}
