import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/empty_state.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: const EmptyState(
        icon: Icons.history,
        title: 'No scans yet',
        message: 'Links you check will appear here.',
      ),
    );
  }
}
