import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../alerts/alerts_controller.dart';
import 'detect_result.dart';
import 'qr_payload.dart';
import 'qr_scanner_screen.dart';
import 'scan_repository.dart';
import 'verdict_card.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _url = TextEditingController();
  bool _loading = false;
  String? _error;
  DetectResult? _result;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  ScanRepository _repo() => ScanRepository(context.read<ApiClient>());

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) return;
    setState(() {
      _url.text = text;
      _result = null;
      _error = null;
    });
  }

  Future<void> _scanQr() async {
    final value = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (value == null || !mounted) return;

    switch (classifyQrPayload(value)) {
      case QrKind.webLink:
        setState(() {
          _url.text = value;
          _result = null;
          _error = null;
        });
        await _check();
      case QrKind.payment:
        setState(() {
          _result = null;
          _error = 'This is a payment (UPI) QR code, not a web link. '
              'Check the payee name carefully before you pay.';
        });
      case QrKind.other:
        setState(() {
          _result = null;
          _error = 'This QR code does not contain a web link.';
        });
    }
  }

  Future<void> _check() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final repo = _repo();
    final alerts = context.read<AlertsController>();
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await repo.detect(_url.text.trim());
      if (mounted) setState(() => _result = result);
      // Phishing/suspicious na pudhu alert create aagirukkum, badge update aagattum
      alerts.refreshUnreadCount();
    } on ApiException catch (e) {
      final message = e.statusCode == 422
          ? 'Please enter a valid link, for example https://example.com'
          : e.message;
      if (mounted) setState(() => _error = message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reportSafe() async {
    final scanId = _result?.scanId;
    if (scanId == null) return;
    final repo = _repo();
    final messenger = ScaffoldMessenger.of(context);

    final comment = await showDialog<String>(
      context: context,
      builder: (_) => const _ReportDialog(),
    );
    if (comment == null) return; // Cancel pannaanga

    try {
      await repo.reportFalsePositive(scanId, comment);
      messenger.showSnackBar(
        const SnackBar(content: Text('Thanks! Your report was sent for review.')),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = _result;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan a link'),
        actions: [
          IconButton(
            tooltip: 'Scan QR code',
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: _loading ? null : _scanQr,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Paste a link you received by SMS, email or chat, or scan a QR code, before you open it.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Form(
            key: _formKey,
            child: TextFormField(
              controller: _url,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.go,
              autocorrect: false,
              enableSuggestions: false,
              onFieldSubmitted: (_) => _loading ? null : _check(),
              onChanged: (_) {
                if (_result != null || _error != null) {
                  setState(() {
                    _result = null;
                    _error = null;
                  });
                }
              },
              decoration: InputDecoration(
                labelText: 'Link (URL)',
                hintText: 'https://example.com/login',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: 'Paste',
                  icon: const Icon(Icons.content_paste),
                  onPressed: _loading ? null : _paste,
                ),
              ),
              validator: (v) {
                final value = (v ?? '').trim();
                if (value.isEmpty) return 'Enter or paste a link';
                if (value.length < 3 || value.length > 2048) {
                  return 'Link length is not valid';
                }
                if (RegExp(r'\s').hasMatch(value)) {
                  return 'A link cannot contain spaces';
                }
                return null;
              },
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _loading ? null : _check,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search),
            label: Text(_loading ? 'Checking...' : 'Check link'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loading ? null : _scanQr,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan QR code'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          if (result != null) ...[
            const SizedBox(height: 16),
            VerdictCard(
              result: result,
              onReportSafe: result.scanId == null ? null : _reportSafe,
            ),
          ],
        ],
      ),
    );
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Report as safe'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Our team will review this website. Only report sites you are sure are safe.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _comment,
            maxLength: 500,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Comment (optional)',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_comment.text.trim()),
          child: const Text('Send report'),
        ),
      ],
    );
  }
}
