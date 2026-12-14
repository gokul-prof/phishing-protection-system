import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_strings.dart';
import 'auth_controller.dart';

/// Logout confirmation dialog kaattum; user OK sonna true return pannum.
Future<bool> confirmLogout(BuildContext context) async {
  final auth = context.read<AuthController>();
  final s = AppStrings.current;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.logOutTitle),
      content: Text(s.logOutBody),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(s.cancel)),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(s.logOut)),
      ],
    ),
  );
  if (ok != true) return false;
  await auth.logout();
  return true;
}
