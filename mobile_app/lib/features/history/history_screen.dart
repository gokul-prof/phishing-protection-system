import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import '../../shared/time_format.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/error_state.dart';
import '../scan/detect_result.dart';
import '../scan/verdict_style.dart';
import 'history_controller.dart';
import 'scan_details_sheet.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _scroll = ScrollController();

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

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.watch<HistoryController>();
    return Scaffold(
      appBar: AppBar(title: Text(s.historyTitle)),
      body: Column(
        children: [
          _filters(c, s),
          if (c.error != null && c.items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(c.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          Expanded(child: _body(c, s)),
        ],
      ),
    );
  }
}
