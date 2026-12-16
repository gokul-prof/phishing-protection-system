import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import '../../core/network/api_client.dart';
import '../alerts/alerts_controller.dart';
import '../history/history_controller.dart';
import '../home/home_controller.dart';
import 'detect_result.dart';
import 'false_positive_dialog.dart';
import 'message_scan_sheet.dart';
import 'qr_payload.dart';
import 'qr_scanner_screen.dart';
import 'scan_repository.dart';
import 'verdict_card.dart';
import 'voice_alert_bridge.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, this.initialUrl, this.sharedUrlListenable});

  final String? initialUrl;
  final ValueListenable<String?>? sharedUrlListenable;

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
  void initState() {
    super.initState();
    final initial = widget.initialUrl?.trim();
    if (initial != null && initial.isNotEmpty) {
      _url.text = initial;
    }
    widget.sharedUrlListenable?.addListener(_onSharedUrl);
    if (widget.sharedUrlListenable?.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onSharedUrl());
    }
  }

  void _onSharedUrl() {
    final incoming = widget.sharedUrlListenable?.value?.trim();
    if (!mounted || incoming == null || incoming.isEmpty) return;
    setState(() {
      _url.text = incoming;
      _result = null;
      _error = null;
    });
    _check();
  }

  @override
  void dispose() {
    widget.sharedUrlListenable?.removeListener(_onSharedUrl);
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

    final s = AppStrings.current;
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
          _error = s.qrPayment;
        });
      case QrKind.other:
        setState(() {
          _result = null;
          _error = s.qrNotLink;
        });
    }
  }

  Future<void> _check() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final repo = _repo();
    final alerts = Provider.of<AlertsController?>(context, listen: false);
    final history = Provider.of<HistoryController?>(context, listen: false);
    final home = Provider.of<HomeController?>(context, listen: false);
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await repo.detect(_url.text.trim());
      if (mounted) {
        setState(() {
          _result = result;
          _loading = false;
        });
      }
      if (result.verdict == Verdict.phishing) {
        unawaited(
          VoiceAlertBridge.speak(
            'Warning! ${result.host} is flagged as a phishing website. Do not enter personal details.',
          ),
        );
      }
      // Phishing/suspicious na pudhu alert, history & home stats update aagattum
      alerts?.refreshUnreadCount();
      history?.refresh();
      home?.refresh();
    } on ApiException catch (e) {
      final message = e.statusCode == 422 ? AppStrings.current.invalidLink : e.message;
      if (mounted) {
        setState(() {
          _error = message;
          _loading = false;
        });
      }
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  Future<void> _reportSafe() async {
    final scanId = _result?.scanId;
    if (scanId == null) return;
    await submitFalsePositiveReport(
      context,
      api: context.read<ApiClient>(),
      scanId: scanId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.s;
    final result = _result;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.scanTitle),
        actions: [
          IconButton(
            tooltip: s.scanQr,
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: _loading ? null : _scanQr,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(s.scanIntro, style: theme.textTheme.bodyMedium),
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
                labelText: s.linkLabel,
                hintText: 'https://example.com/login',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: s.paste,
                  icon: const Icon(Icons.content_paste),
                  onPressed: _loading ? null : _paste,
                ),
              ),
              validator: (v) {
                final value = (v ?? '').trim();
                if (value.isEmpty) return s.enterLink;
                if (value.length < 3 || value.length > 2048) return s.linkLength;
                if (RegExp(r'\s').hasMatch(value)) return s.noSpaces;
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
            label: Text(_loading ? s.checking : s.checkLink),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loading ? null : _scanQr,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(s.scanQr),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loading
                ? null
                : () => showMessageLinkCheckerSheet(context, repository: _repo()),
            icon: const Icon(Icons.mark_email_read_outlined),
            label: const Text('Check SMS / Email Message Links'),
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
