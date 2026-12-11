import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/app_strings.dart';
import '../../core/i18n/i18n_extension.dart';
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
    final s = AppStrings.current;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.removeDeviceTitle),
        content: Text(s.removeDeviceBody(device.name)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(s.remove)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await repo.delete(device.deviceId);
      messenger.showSnackBar(SnackBar(content: Text(s.deviceRemoved)));
      await _load();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget _body(AppStrings s) {
    if (_loading && _devices.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _devices.isEmpty) {
      return ErrorState(message: _error!, onRetry: _load);
    }
    if (_devices.isEmpty) {
      return EmptyState(
        icon: Icons.phone_android,
        title: s.noDevicesTitle,
        message: s.noDevicesMsg,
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
          final added = s.addedOn(formatDateTime(d.registeredAt));
          return Card(
            child: ListTile(
              leading: Icon(d.platform == 'ios' ? Icons.phone_iphone : Icons.phone_android),
              title: Text(d.name),
              subtitle: Text(isThis ? '${s.thisPhone} · $added' : added),
              trailing: isThis
                  ? null
                  : IconButton(
                      tooltip: s.remove,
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
    final s = context.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.myDevices)),
      body: _body(s),
    );
  }
}
