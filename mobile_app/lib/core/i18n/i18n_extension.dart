import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app_strings.dart';
import 'language_controller.dart';

extension AppStringsContext on BuildContext {
  /// build() ulla mattum use pannunga. Language maarina widget thaane rebuild aagum.
  /// Callbacks-la AppStrings.current use pannunga.
  AppStrings get s => Provider.of<LanguageController>(this).strings;
}
