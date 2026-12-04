import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/empty_state.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alerts')),
      body: const EmptyState(
        icon: Icons.notifications_none,
        title: 'No alerts',
        message: 'Warnings about dangerous websites will appear here.',
      ),
    );
  }
}
