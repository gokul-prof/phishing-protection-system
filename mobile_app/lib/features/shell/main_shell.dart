import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/i18n_extension.dart';
import '../../core/network/api_client.dart';
import '../alerts/alerts_controller.dart';
import '../alerts/alerts_repository.dart';
import '../alerts/alerts_screen.dart';
import '../devices/device_storage.dart';
import '../devices/devices_repository.dart';
import '../history/history_controller.dart';
import '../history/history_repository.dart';
import '../history/history_screen.dart';
import '../home/dashboard_repository.dart';
import '../home/home_controller.dart';
import '../home/home_screen.dart';
import '../protection/android_protection_bridge.dart';
import '../protection/android_protection_controller.dart';
import '../protection/ios_protection_controller.dart';
import '../scan/scan_screen.dart';
import '../settings/settings_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _index = 0;
  final ValueNotifier<String?> _sharedUrl = ValueNotifier<String?>(null);
  final AndroidProtectionBridge _androidBridge = AndroidProtectionBridge();
  BuildContext? _providerContext;

  late final List<Widget> _screens = <Widget>[
    const HomeScreen(),
    ScanScreen(sharedUrlListenable: _sharedUrl),
    const HistoryScreen(),
    const AlertsScreen(),
    const SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkSharedUrl();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sharedUrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAllFromResume();
      _checkSharedUrl();
    }
  }

  void _refreshAllFromResume() {
    final ctx = _providerContext;
    if (ctx == null || !mounted) return;
    ctx.read<HomeController>().refresh();
    ctx.read<HistoryController>().refresh();
    ctx.read<AlertsController>().refreshUnreadCount();
    ctx.read<AndroidProtectionController>().refresh();
    ctx.read<IosProtectionController>().refresh();
  }

  Future<void> _checkSharedUrl() async {
    final shared = await _androidBridge.consumeSharedUrl();
    if (!mounted || shared == null || shared.isEmpty) return;
    setState(() => _index = 1);
    _sharedUrl.value = null;
    _sharedUrl.value = shared;
  }

  @override
  Widget build(BuildContext context) {
    void onThreatEventsSynced(BuildContext ctx) {
      ctx.read<HomeController>().refresh();
      ctx.read<AlertsController>().refreshUnreadCount();
      ctx.read<HistoryController>().refresh();
    }

    // Controllers MainShell-oda lifetime: logout pannina dispose aagum
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (ctx) => AlertsController(AlertsRepository(ctx.read<ApiClient>()))..refresh(),
        ),
        ChangeNotifierProvider(
          create: (ctx) => HistoryController(HistoryRepository(ctx.read<ApiClient>()))..refresh(),
        ),
        ChangeNotifierProvider(
          create: (ctx) {
            final api = ctx.read<ApiClient>();
            return HomeController(
              DashboardRepository(api),
              DevicesRepository(api),
              DeviceStorage(),
            )..refresh();
          },
        ),
        ChangeNotifierProvider(
          create: (ctx) => AndroidProtectionController(
            DashboardRepository(ctx.read<ApiClient>()),
            null,
            () => onThreatEventsSynced(ctx),
          )..init(),
        ),
        ChangeNotifierProvider(
          create: (ctx) => IosProtectionController(
            DashboardRepository(ctx.read<ApiClient>()),
            null,
            () => onThreatEventsSynced(ctx),
          )..init(),
        ),
      ],
      child: Builder(
        builder: (context) {
          _providerContext = context;
          final s = context.s;
          final unread = context.watch<AlertsController>().unreadCount;
          return Scaffold(
            body: IndexedStack(index: _index, children: _screens),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) {
                setState(() => _index = i);
                final alerts = context.read<AlertsController>();
                if (i == 0) {
                  context.read<HomeController>().refresh();
                  context.read<AndroidProtectionController>().refresh();
                  context.read<IosProtectionController>().refresh();
                }
                if (i == 2) {
                  context.read<HistoryController>().refresh();
                  context.read<AndroidProtectionController>().refresh();
                  context.read<IosProtectionController>().refresh();
                }
                if (i == 3) {
                  alerts.refresh();
                } else {
                  alerts.refreshUnreadCount();
                }
              },
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home),
                  label: s.navHome,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.search),
                  selectedIcon: const Icon(Icons.search),
                  label: s.navScan,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.history),
                  selectedIcon: const Icon(Icons.history),
                  label: s.navHistory,
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text('$unread'),
                    child: const Icon(Icons.notifications_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text('$unread'),
                    child: const Icon(Icons.notifications),
                  ),
                  label: s.navAlerts,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.settings_outlined),
                  selectedIcon: const Icon(Icons.settings),
                  label: s.navSettings,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
