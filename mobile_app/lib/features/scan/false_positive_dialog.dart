import 'package:material_ui/material_ui.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import '../../core/network/api_client.dart';
import 'scan_repository.dart';

/// User false positive report anuppa comment vaangittu backend-ku anuppum.
Future<void> submitFalsePositiveReport(
  BuildContext context, {
  required ApiClient api,
  required String scanId,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final s = AppStrings.current;

  final comment = await showDialog<String>(
    context: context,
    builder: (_) => const _FalsePositiveDialog(),
  );
  if (comment == null) return;

  try {
    await ScanRepository(api).reportFalsePositive(scanId, comment);
    messenger.showSnackBar(SnackBar(content: Text(s.reportSent)));
  } on ApiException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}

class _FalsePositiveDialog extends StatefulWidget {
  const _FalsePositiveDialog();

  @override
  State<_FalsePositiveDialog> createState() => _FalsePositiveDialogState();
}

class _FalsePositiveDialogState extends State<_FalsePositiveDialog> {
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AlertDialog(
      title: Text(s.reportTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.reportBody),
          const SizedBox(height: 12),
          TextField(
            controller: _comment,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: s.commentOptional,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_comment.text.trim()),
          child: Text(s.sendReport),
        ),
      ],
    );
  }
}
