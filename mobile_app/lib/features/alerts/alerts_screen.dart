import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/time_format.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/error_state.dart';
import 'alert_item.dart';
import 'alerts_controller.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
        context.read<AlertsController>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _open(AlertsController c, AlertItem alert) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await c.markRead(alert);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  String _title(AppStrings s, AlertItem a) =>
      a.severity == 'high' ? s.alertPhishingTitle : s.alertSuspiciousTitle;

  String _message(AppStrings s, AlertItem a) {
    final host = a.host;
    if (host == null) return a.message; // Theriyaadha format na server text
    return a.severity == 'high' ? s.alertPhishingMsg(host) : s.alertSuspiciousMsg(host);
  }

  Widget _body(AlertsController c, AppStrings s) {
    if (c.loading && c.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (c.error != null && c.items.isEmpty) {
      return ErrorState(message: c.error!, onRetry: c.refresh);
    }
    if (c.items.isEmpty) {
      return EmptyState(
        icon: Icons.notifications_none,
        title: c.unreadOnly ? s.noUnreadTitle : s.noAlertsTitle,
        message: c.unreadOnly ? s.noUnreadMsg : s.noAlertsMsg,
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
          final alert = c.items[index];
          final isHigh = alert.severity == 'high';
          final color = isHigh ? AppTheme.danger : AppTheme.warning;
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(isHigh ? Icons.gpp_bad : Icons.warning_amber_rounded, color: color),
            ),
            title: Text(
              _title(s, alert),
              style: TextStyle(fontWeight: alert.isRead ? FontWeight.normal : FontWeight.bold),
            ),
            subtitle: Text('${_message(s, alert)}\n${timeAgo(alert.createdAt)}'),
            isThreeLine: true,
            trailing: alert.isRead
                ? null
                : Icon(Icons.circle, size: 12, color: Theme.of(context).colorScheme.primary),
            onTap: () => _open(c, alert),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = context.watch<AlertsController>();
    return Scaffold(
      appBar: AppBar(title: Text(s.alertsTitle)),
      body: Column(
        children: [
          SwitchListTile(
            title: Text(s.unreadOnly),
            value: c.unreadOnly,
            onChanged: c.setUnreadOnly,
          ),
          const Divider(height: 1),
          Expanded(child: _body(c, s)),
        ],
      ),
    );
  }
}
