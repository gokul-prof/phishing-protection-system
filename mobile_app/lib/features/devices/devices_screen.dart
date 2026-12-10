import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../shared/time_format.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/error_state.dart';
import 'device_info.dart';
import 'device_storage.dart';
import 'devices_repository.dart';

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key});

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  List<DeviceInfo> _devices = [];
  String? _thisDeviceId;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  DevicesRepository _repo() => DevicesRepository(context.read<ApiClient>());

  Future<void> _load() async {
    final repo = _repo();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await repo.list();
      final id = await DeviceStorage().read();
      if (mounted) {
        setState(() {
          _devices = list;
          _thisDeviceId = id;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _delete(DeviceInfo device) async {
    final repo = _repo();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this device?'),
        content: Text('"${device.name}" will be removed from your account.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await repo.delete(device.deviceId);
      messenger.showSnackBar(const SnackBar(content: Text('Device removed')));
      await _load();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget _body() {
    if (_loading && _devices.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _devices.isEmpty) {
      return ErrorState(message: _error!, onRetry: _load);
    }
    if (_devices.isEmpty) {
      return const EmptyState(
        icon: Icons.phone_android,
        title: 'No devices',
        message: 'Devices you use with this account will appear here.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _devices.length,
        itemBuilder: (context, index) {
          final d = _devices[index];
          final isThis = d.deviceId == _thisDeviceId;
          return Card(
            child: ListTile(
              leading: Icon(d.platform == 'ios' ? Icons.phone_iphone : Icons.phone_android),
              title: Text(d.name),
              subtitle: Text(
                '${isThis ? 'This phone · ' : ''}Added ${formatDateTime(d.registeredAt)}',
              ),
              trailing: isThis
                  ? null
                  : IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(d),
                    ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My devices')),
      body: _body(),
    );
  }
}
