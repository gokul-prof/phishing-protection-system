import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
      ],
      child: Builder(
        builder: (context) {
          final unread = context.watch<AlertsController>().unreadCount;
          return Scaffold(
            body: IndexedStack(index: _index, children: _screens),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) {
                setState(() => _index = i);
                final alerts = context.read<AlertsController>();
                if (i == 0) context.read<HomeController>().refresh();
                if (i == 2) context.read<HistoryController>().refresh();
                if (i == 3) {
                  alerts.refresh();
                } else {
                  alerts.refreshUnreadCount();
                }
              },
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Home',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.search),
                  selectedIcon: Icon(Icons.search),
                  label: 'Scan',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.history),
                  selectedIcon: Icon(Icons.history),
                  label: 'History',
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
                  label: 'Alerts',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Settings',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
