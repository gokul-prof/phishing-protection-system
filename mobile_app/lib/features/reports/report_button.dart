import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import '../../core/network/api_client.dart';
import 'report_service.dart';

/// Scan-oda PDF report-a download panni share sheet-la kaattum (Drive, WhatsApp, Files...).
class ReportButton extends StatefulWidget {
  const ReportButton({super.key, required this.scanId});

  final String scanId;

  @override
  State<ReportButton> createState() => _ReportButtonState();
}

class _ReportButtonState extends State<ReportButton> {
  bool _busy = false;

  Future<void> _share() async {
    final api = context.read<ApiClient>();
    final messenger = ScaffoldMessenger.of(context);
    final strings = AppStrings.current;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;

    setState(() => _busy = true);
    try {
      final file = await ReportService(api).downloadScanReport(widget.scanId);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          title: strings.reportShareTitle,
          subject: strings.reportShareTitle,
          sharePositionOrigin: origin,
        ),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on FileSystemException {
      messenger.showSnackBar(SnackBar(content: Text(strings.reportFileError)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return OutlinedButton.icon(
      onPressed: _busy ? null : _share,
      icon: _busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.picture_as_pdf),
      label: Text(_busy ? s.pdfPreparing : s.pdfReport),
    );
  }
}
