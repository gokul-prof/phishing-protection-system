import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/empty_state.dart';

class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan a link')),
      body: const EmptyState(
        icon: Icons.link,
        title: 'Check a link',
        message: 'You will be able to paste a URL or scan a QR code here.',
      ),
    );
  }
}
