import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import '../../shared/time_format.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/error_state.dart';
import '../protection/android_protection_controller.dart';
import '../protection/ios_protection_controller.dart';
import '../protection/protection_models.dart';
import '../protection/protection_widgets.dart';
import '../scan/detect_result.dart';
import '../scan/verdict_style.dart';
import 'history_controller.dart';
import 'scan_details_sheet.dart';

enum _HistoryMode { scans, autoProtection }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _scroll = ScrollController();
  _HistoryMode _mode = _HistoryMode.scans;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
        context.read<HistoryController>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Widget _filters(HistoryController c, AppStrings s) {
    Widget chip(String label, Verdict? value) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(label),
            selected: c.filter == value,
            onSelected: (_) => c.setFilter(value),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          chip(s.filterAll, null),
          chip(s.dangerous, Verdict.phishing),
          chip(s.suspicious, Verdict.suspicious),
          chip(s.safe, Verdict.legitimate),
        ],
      ),
    );
  }

  Widget _body(HistoryController c, AppStrings s) {
    if (c.loading && c.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (c.error != null && c.items.isEmpty) {
      return ErrorState(message: c.error!, onRetry: c.refresh);
    }
    if (c.items.isEmpty) {
      return EmptyState(
        icon: Icons.history,
        title: c.filter == null ? s.noScansTitle : s.noResultsTitle,
        message: c.filter == null ? s.noScansMsg : s.noResultsMsg,
      );
    }
    return RefreshIndicator(
      onRefresh: c.refresh,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: c.items.length + (c.loadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= c.items.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final item = c.items[index];
          final color = verdictColor(item.verdict);
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(verdictIcon(item.verdict), color: color),
            ),
            title: Text(item.host, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${verdictLabel(item.verdict)} · ${timeAgo(item.createdAt)}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showScanDetails(context, item, c),
          );
        },
      ),
    );
  }

  Widget _autoProtectionBody({
    required String subtitle,
    required List<ProtectionHistoryEvent> events,
    required Future<void> Function() onRefresh,
    required VoidCallback onClear,
    required AppStrings s,
  }) {
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
              if (events.isNotEmpty)
                TextButton.icon(
                  onPressed: onClear,
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: Text(s.clearHistory),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (events.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: EmptyState(
                icon: Icons.shield_outlined,
                title: s.protectionHistoryTitle,
                message: s.noProtectionEvents,
              ),
            )
          else
            for (final event in events) ProtectionEventTile(event: event),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.watch<HistoryController>();
    final android = Provider.of<AndroidProtectionController?>(context);
    final ios = Provider.of<IosProtectionController?>(context);
    final hasAndroid = android?.status.supported ?? false;
    final hasIos = !hasAndroid && (ios?.status.supported ?? false);
    final showAutoTab = hasAndroid || hasIos;
    final autoEvents = hasAndroid ? android!.history : (hasIos ? ios!.history : const <ProtectionHistoryEvent>[]);
    final activeMode = showAutoTab ? _mode : _HistoryMode.scans;

    return Scaffold(
      appBar: AppBar(title: Text(s.historyTitle)),
      body: Column(
        children: [
          if (showAutoTab)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<_HistoryMode>(
                  segments: [
                    ButtonSegment(
                      value: _HistoryMode.scans,
                      icon: const Icon(Icons.link),
                      label: Text(s.historyTabScans),
                    ),
                    ButtonSegment(
                      value: _HistoryMode.autoProtection,
                      icon: const Icon(Icons.shield_outlined),
                      label: Text(
                        autoEvents.isEmpty
                            ? s.historyTabAutoProtection
                            : '${s.historyTabAutoProtection} (${autoEvents.length})',
                      ),
                    ),
                  ],
                  selected: {activeMode},
                  onSelectionChanged: (sel) {
                    setState(() => _mode = sel.first);
                    if (sel.first == _HistoryMode.autoProtection) {
                      if (hasAndroid) android!.refresh();
                      if (hasIos) ios!.refresh();
                    }
                  },
                ),
              ),
            ),
          if (activeMode == _HistoryMode.scans) ...[
            _filters(c, s),
            if (c.error != null && c.items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Text(c.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            Expanded(child: _body(c, s)),
          ] else if (hasAndroid)
            Expanded(
              child: _autoProtectionBody(
                subtitle: s.autoHistorySubtitle,
                events: android!.history,
                onRefresh: android.refresh,
                onClear: android.clearHistory,
                s: s,
              ),
            )
          else if (hasIos)
            Expanded(
              child: _autoProtectionBody(
                subtitle: s.safariHistorySubtitle,
                events: ios!.history,
                onRefresh: ios.refresh,
                onClear: ios.clearHistory,
                s: s,
              ),
            ),
        ],
      ),
    );
  }
}
