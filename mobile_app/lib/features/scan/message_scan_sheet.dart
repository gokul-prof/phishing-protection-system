import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import 'detect_result.dart';
import 'scan_repository.dart';
import 'verdict_style.dart';
import 'voice_alert_bridge.dart';

Future<void> showMessageLinkCheckerSheet(
  BuildContext context, {
  required ScanRepository repository,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _MessageLinkCheckerSheet(repository: repository),
  );
}

class _MessageLinkCheckerSheet extends StatefulWidget {
  const _MessageLinkCheckerSheet({required this.repository});

  final ScanRepository repository;

  @override
  State<_MessageLinkCheckerSheet> createState() =>
      _MessageLinkCheckerSheetState();
}

class _MessageLinkCheckerSheetState extends State<_MessageLinkCheckerSheet> {
  final _textController = TextEditingController();
  String _channel = 'sms';
  bool _loading = false;
  String? _error;
  MessageAnalyzeResult? _result;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    final text = _textController.text.trim();
    if (text.length < 3) {
      setState(() => _error = 'Paste an SMS or Email message to check links.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final res = await widget.repository.analyzeMessage(
        channel: _channel,
        text: text,
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _loading = false;
      });
      if (res.voiceAlertText != null) {
        await VoiceAlertBridge.speak(res.voiceAlertText!);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final res = _result;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.mark_email_read_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Email & SMS Link Checker',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'sms', label: Text('SMS')),
                ButtonSegment(value: 'email', label: Text('Email')),
                ButtonSegment(value: 'chat', label: Text('Chat')),
              ],
              selected: {_channel},
              onSelectionChanged: (v) => setState(() => _channel = v.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _textController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Paste suspicious message text',
                hintText:
                    'Example: Urgent KYC blocked! Verify at http://hdfc-kyc-verify.xyz',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _loading ? null : _analyze,
              icon: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.shield_outlined),
              label: Text(_loading ? 'Scanning links...' : 'Extract & Scan Links'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (res != null) ...[
              const SizedBox(height: 14),
              Card(
                color: verdictColor(res.overallVerdict).withValues(alpha: 0.12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            verdictIcon(res.overallVerdict),
                            color: verdictColor(res.overallVerdict),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              res.emergencyAlert
                                  ? 'EMERGENCY PHISHING ALERT'
                                  : 'Extracted ${res.extractedUrlsCount} link(s): ${res.overallVerdict.name.toUpperCase()}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: verdictColor(res.overallVerdict),
                              ),
                            ),
                          ),
                          if (res.voiceAlertText != null)
                            IconButton(
                              tooltip: 'Speak warning',
                              icon: const Icon(Icons.volume_up),
                              onPressed: () =>
                                  VoiceAlertBridge.speak(res.voiceAlertText!),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(res.safetyExplanation),
                      if (res.cues.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: res.cues
                              .map((c) => Chip(label: Text(c)))
                              .toList(),
                        ),
                      ],
                      for (final link in res.links)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            verdictIcon(link.verdict ?? Verdict.suspicious),
                            color: verdictColor(link.verdict ?? Verdict.suspicious),
                          ),
                          title: Text(link.host ?? link.url),
                          subtitle: Text(link.reason),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
