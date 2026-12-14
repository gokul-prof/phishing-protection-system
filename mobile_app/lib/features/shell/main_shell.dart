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
import '../protection/android_protection_controller.dart';
import '../protection/ios_protection_controller.dart';
import '../scan/scan_screen.dart';
import '../settings/settings_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static const _screens = <Widget>[
    HomeScreen(),
    ScanScreen(),
    HistoryScreen(),
    AlertsScreen(),
    SettingsScreen(),
  ];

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
