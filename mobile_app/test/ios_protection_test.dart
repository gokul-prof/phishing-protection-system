import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mobile_app/core/i18n/app_strings.dart';
import 'package:mobile_app/core/i18n/language_controller.dart';
import 'package:mobile_app/core/network/api_client.dart';
import 'package:mobile_app/core/storage/token_storage.dart';
import 'package:mobile_app/features/history/history_controller.dart';
import 'package:mobile_app/features/history/history_repository.dart';
import 'package:mobile_app/features/history/history_screen.dart';
import 'package:mobile_app/features/home/dashboard_models.dart';
import 'package:mobile_app/features/home/dashboard_repository.dart';
import 'package:mobile_app/features/protection/ios_protection_bridge.dart';
import 'package:mobile_app/features/protection/ios_protection_controller.dart';
import 'package:mobile_app/features/protection/ios_protection_screen.dart';
import 'package:mobile_app/features/protection/protection_models.dart';
import 'package:mobile_app/features/scan/detect_result.dart';

class _FakeIosBridge extends IosProtectionBridge {
  IosProtectionStatus current = const IosProtectionStatus(
    supported: true,
    enabled: false,
    contentBlockerEnabled: false,
    hasNotificationPermission: false,
    blockPhishing: true,
    notifySuspicious: true,
    inspectedCount: 5,
    blockedCount: 1,
    warnedCount: 1,
    blocklistCount: 24,
    lastSyncMs: 1700000000000,
  );
  List<ProtectionHistoryEvent> events = [
    ProtectionHistoryEvent(
      domain: 'paypal-secure-login-verify.xyz',
      action: 'warned',
      reason: 'Possible brand impersonation domain (paypal)',
      timestamp: DateTime.now(),
    ),
  ];
  bool blocklistUpdated = false;
  bool permissionRequested = false;

  @override
  Future<IosProtectionStatus> getStatus() async => current;

  @override
  Future<IosProtectionStatus> setEnabled(bool enabled) async {
    current = IosProtectionStatus(
      supported: true,
      enabled: enabled,
      contentBlockerEnabled: current.contentBlockerEnabled,
      hasNotificationPermission: current.hasNotificationPermission,
      blockPhishing: current.blockPhishing,
      notifySuspicious: current.notifySuspicious,
      inspectedCount: current.inspectedCount,
      blockedCount: current.blockedCount,
      warnedCount: current.warnedCount,
      blocklistCount: current.blocklistCount,
      lastSyncMs: current.lastSyncMs,
    );
    return current;
  }

  @override
  Future<IosProtectionStatus> updateBlocklist({
    required List<String> blockedHosts,
    required List<String> allowlistedHosts,
  }) async {
    blocklistUpdated = true;
    return current;
  }

  @override
  Future<bool> requestNotificationPermission() async {
    permissionRequested = true;
    return true;
  }

  @override
  Future<List<ProtectionHistoryEvent>> getHistory() async => events;

  @override
  Future<IosProtectionStatus> clearHistory() async {
    events = [];
    return current;
  }
}

class _FakeDashboardRepository extends DashboardRepository {
  _FakeDashboardRepository() : super(ApiClient(TokenStorage()));

  bool? lastEnabledCall;
  List<ProtectionHistoryEvent> syncedEvents = [];

  @override
  Future<int> reportProtectionEvents({
    required String source,
    required List<ProtectionHistoryEvent> events,
  }) async {
    syncedEvents.addAll(events);
    return events.length;
  }

  @override
  Future<ThreatSyncData> fetchThreatBlocklist({int limit = 1000}) async =>
      const ThreatSyncData(
        blockedHosts: ['evil-safari-phish.example'],
        allowlistedHosts: [],
        count: 1,
      );

  @override
  Future<ProtectionStatus> setProtection(bool enabled) async {
    lastEnabledCall = enabled;
    return ProtectionStatus(
      enabled: enabled,
      blockPhishing: true,
      notifySuspicious: true,
      deviceCount: 1,
    );
  }
}

class _FakeHistoryRepository extends HistoryRepository {
  _FakeHistoryRepository() : super(ApiClient(TokenStorage()));

  @override
  Future<HistoryPageData> fetch({
    required int page,
    required int pageSize,
    Verdict? verdict,
  }) async =>
      const HistoryPageData([], 0);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('IosProtectionController syncs threats and toggles protection', () async {
    final bridge = _FakeIosBridge();
    final repo = _FakeDashboardRepository();
    final controller = IosProtectionController(repo, bridge);

    await controller.init();
    expect(controller.status.supported, isTrue);
    expect(controller.history.length, 1);

    await controller.setEnabled(true);
    expect(bridge.blocklistUpdated, isTrue);
    expect(bridge.permissionRequested, isTrue);
    expect(controller.status.enabled, isTrue);
    expect(repo.lastEnabledCall, isTrue);

    await controller.setEnabled(false);
    expect(controller.status.enabled, isFalse);
    expect(repo.lastEnabledCall, isFalse);
  });

  testWidgets('IosProtectionScreen displays Safari setup, limits, and history', (tester) async {
    final bridge = _FakeIosBridge();
    final repo = _FakeDashboardRepository();
    final controller = IosProtectionController(repo, bridge);
    await controller.init();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LanguageController()),
          ChangeNotifierProvider.value(value: controller),
        ],
        child: const MaterialApp(home: IosProtectionScreen()),
      ),
    );

    final s = AppStrings(AppLanguage.english);
    expect(find.text(s.iosProtectionTitle), findsWidgets);
    expect(find.text(s.contentBlockerDisabled), findsOneWidget);
    expect(find.text(s.notifPermMissing), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text(s.iosPlatformLimitsTitle),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(s.iosPlatformLimitsTitle), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('paypal-secure-login-verify.xyz'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('paypal-secure-login-verify.xyz'), findsOneWidget);
  });

  testWidgets('HistoryScreen shows Auto protection tab for iOS Safari detections', (tester) async {
    final bridge = _FakeIosBridge();
    final repo = _FakeDashboardRepository();
    final ios = IosProtectionController(repo, bridge);
    await ios.init();

    final historyController = HistoryController(_FakeHistoryRepository());
    await historyController.refresh();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LanguageController()),
          ChangeNotifierProvider.value(value: historyController),
          ChangeNotifierProvider.value(value: ios),
        ],
        child: const MaterialApp(home: HistoryScreen()),
      ),
    );

    final s = AppStrings(AppLanguage.english);
    await tester.tap(find.text('${s.historyTabAutoProtection} (1)'));
    await tester.pumpAndSettle();

    expect(find.text('paypal-secure-login-verify.xyz'), findsOneWidget);
  });

  test('Phase 8 iOS strings are localized in English, Tamil, and Tanglish', () {
    for (final lang in AppLanguage.values) {
      final s = AppStrings(lang);
      expect(s.iosProtectionTitle, isNotEmpty);
      expect(s.iosEnableStepsBody, isNotEmpty);
      expect(s.iosPlatformLimitsBody, isNotEmpty);
      expect(s.safariHistorySubtitle, isNotEmpty);
    }
    final ta = AppStrings(AppLanguage.tamil);
    expect(RegExp(r'[\u0B80-\u0BFF]').hasMatch(ta.iosEnableStepsTitle), isTrue);
    expect(RegExp(r'[\u0B80-\u0BFF]').hasMatch(ta.iosPlatformLimitsTitle), isTrue);
  });
}
