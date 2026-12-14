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
import 'package:mobile_app/features/protection/android_protection_bridge.dart';
import 'package:mobile_app/features/protection/android_protection_controller.dart';
import 'package:mobile_app/features/protection/protection_models.dart';
import 'package:mobile_app/features/protection/protection_screen.dart';
import 'package:mobile_app/features/scan/detect_result.dart';
import 'package:mobile_app/features/scan/scan_screen.dart';
import 'package:mobile_app/features/scan/verdict_card.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient() : super(TokenStorage());

  String? lastDetectedUrl;

  @override
  Future<dynamic> postJson(
    String path,
    Map<String, dynamic> body, {
    bool auth = true,
  }) async {
    lastDetectedUrl = body['url'] as String?;
    return {
      'url': lastDetectedUrl,
      'host': 'hdfc-kyc-verify-update-login.xyz',
      'verdict': 'phishing',
      'risk_score': 0.94,
      'reason': 'ML model',
      'model_name': 'xgb-v1',
      'disclaimer': 'Estimate only',
      'scan_id': 'scan9999',
    };
  }
}

class _FakeBridge extends AndroidProtectionBridge {
  AndroidProtectionStatus current = const AndroidProtectionStatus(
    supported: true,
    state: AndroidVpnState.stopped,
    lastError: null,
    hasVpnConsent: false,
    hasNotificationPermission: true,
    privateDnsActive: false,
    privateDnsServer: null,
    blockPhishing: true,
    notifySuspicious: true,
    inspectedCount: 12,
    blockedCount: 2,
    warnedCount: 1,
    blocklistCount: 50,
    lastSyncMs: 1700000000000,
  );
  List<ProtectionHistoryEvent> events = [
    ProtectionHistoryEvent(
      domain: 'phishing-test.invalid',
      action: 'blocked',
      reason: 'Matched phishing threat blocklist',
      timestamp: DateTime.now(),
    ),
  ];
  bool startCalled = false;
  bool stopCalled = false;
  bool blocklistUpdated = false;

  @override
  Future<AndroidProtectionStatus> getStatus() async => current;

  @override
  Future<StartVpnOutcome> prepareAndStart() async {
    startCalled = true;
    current = AndroidProtectionStatus(
      supported: true,
      state: AndroidVpnState.active,
      lastError: null,
      hasVpnConsent: true,
      hasNotificationPermission: current.hasNotificationPermission,
      privateDnsActive: current.privateDnsActive,
      privateDnsServer: current.privateDnsServer,
      blockPhishing: current.blockPhishing,
      notifySuspicious: current.notifySuspicious,
      inspectedCount: current.inspectedCount,
      blockedCount: current.blockedCount,
      warnedCount: current.warnedCount,
      blocklistCount: current.blocklistCount,
      lastSyncMs: current.lastSyncMs,
    );
    return StartVpnOutcome(started: true, status: current);
  }

  @override
  Future<AndroidProtectionStatus> stop() async {
    stopCalled = true;
    current = AndroidProtectionStatus(
      supported: true,
      state: AndroidVpnState.stopped,
      lastError: null,
      hasVpnConsent: current.hasVpnConsent,
      hasNotificationPermission: current.hasNotificationPermission,
      privateDnsActive: current.privateDnsActive,
      privateDnsServer: current.privateDnsServer,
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
  Future<AndroidProtectionStatus> updateBlocklist({
    required List<String> blockedHosts,
    required List<String> allowlistedHosts,
  }) async {
    blocklistUpdated = true;
    return current;
  }

  @override
  Future<List<ProtectionHistoryEvent>> getHistory() async => events;

  @override
  Future<void> clearHistory() async {
    events = [];
  }

  @override
  Stream<AndroidProtectionStatus> statusStream() => const Stream.empty();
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
        blockedHosts: ['evil-phish.example'],
        allowlistedHosts: ['safe.example'],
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
  test('AndroidProtectionController syncs blocklist, uploads threat events, and starts/stops VPN', () async {
    SharedPreferences.setMockInitialValues({});
    final bridge = _FakeBridge();
    final repo = _FakeDashboardRepository();
    var callbackTriggered = false;
    final controller = AndroidProtectionController(
      repo,
      bridge,
      () => callbackTriggered = true,
    );

    await controller.init();
    expect(controller.status.supported, isTrue);
    expect(controller.history.length, 1);
    expect(repo.syncedEvents.length, 1);
    expect(repo.syncedEvents.first.domain, 'phishing-test.invalid');
    expect(callbackTriggered, isTrue);

    // Refreshing again without new events does not re-upload already synced events
    await controller.refresh();
    expect(repo.syncedEvents.length, 1);

    final started = await controller.startProtection();
    expect(started, isTrue);
    expect(bridge.blocklistUpdated, isTrue);
    expect(bridge.startCalled, isTrue);
    expect(repo.lastEnabledCall, isTrue);
    expect(controller.status.isActive, isTrue);

    await controller.stopProtection();
    expect(bridge.stopCalled, isTrue);
    expect(repo.lastEnabledCall, isFalse);
    expect(controller.status.isActive, isFalse);
  });

  testWidgets('ProtectionScreen shows pre-consent dialog, warnings, and history', (tester) async {
    final bridge = _FakeBridge();
    bridge.current = const AndroidProtectionStatus(
      supported: true,
      state: AndroidVpnState.stopped,
      lastError: null,
      hasVpnConsent: false,
      hasNotificationPermission: false,
      privateDnsActive: true,
      privateDnsServer: 'dns.google',
      blockPhishing: true,
      notifySuspicious: true,
      inspectedCount: 12,
      blockedCount: 2,
      warnedCount: 1,
      blocklistCount: 50,
      lastSyncMs: 1700000000000,
    );
    final repo = _FakeDashboardRepository();
    final controller = AndroidProtectionController(repo, bridge);
    await controller.init();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LanguageController()),
          ChangeNotifierProvider.value(value: controller),
        ],
        child: const MaterialApp(home: ProtectionScreen()),
      ),
    );

    final s = AppStrings(AppLanguage.english);
    expect(find.text(s.privateDnsWarningTitle), findsOneWidget);
    expect(find.text(s.notifPermMissing), findsOneWidget);

    await tester.tap(find.text(s.startProtection));
    await tester.pumpAndSettle();
    expect(find.text(s.vpnConsentTitle), findsOneWidget);

    await tester.tap(find.text(s.vpnConsentAllow));
    await tester.pumpAndSettle();
    expect(bridge.startCalled, isTrue);
    expect(find.text(s.vpnStatusActive), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('phishing-test.invalid'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('phishing-test.invalid'), findsOneWidget);
  });

  test('Phase 7 strings are localized across English, Tamil, and Tanglish', () {
    for (final lang in AppLanguage.values) {
      final s = AppStrings(lang);
      expect(s.vpnConsentTitle, isNotEmpty);
      expect(s.vpnConsentBody, isNotEmpty);
      expect(s.protectionScopeBody, isNotEmpty);
      expect(s.privateDnsWarningBody('dns.google'), contains('dns.google'));
    }
    final ta = AppStrings(AppLanguage.tamil);
    expect(RegExp(r'[\u0B80-\u0BFF]').hasMatch(ta.androidProtectionTitle), isTrue);
    expect(RegExp(r'[\u0B80-\u0BFF]').hasMatch(ta.vpnConsentTitle), isTrue);
    expect(RegExp(r'[\u0B80-\u0BFF]').hasMatch(ta.historyTabAutoProtection), isTrue);
  });

  testWidgets('HistoryScreen shows Auto protection tab with VPN blocked events', (tester) async {
    final bridge = _FakeBridge();
    final repo = _FakeDashboardRepository();
    final android = AndroidProtectionController(repo, bridge);
    await android.init();

    final historyController = HistoryController(_FakeHistoryRepository());
    await historyController.refresh();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LanguageController()),
          ChangeNotifierProvider.value(value: historyController),
          ChangeNotifierProvider.value(value: android),
        ],
        child: const MaterialApp(home: HistoryScreen()),
      ),
    );

    final s = AppStrings(AppLanguage.english);
    await tester.tap(find.text('${s.historyTabAutoProtection} (1)'));
    await tester.pumpAndSettle();

    expect(find.text('phishing-test.invalid'), findsOneWidget);
  });

  testWidgets('Pushed ScanScreen works without MainShell providers', (tester) async {
    final api = _FakeApiClient();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LanguageController()),
          Provider<ApiClient>.value(value: api),
        ],
        child: const MaterialApp(
          home: ScanScreen(initialUrl: 'https://hdfc-kyc-verify-update-login.xyz'),
        ),
      ),
    );

    final s = AppStrings(AppLanguage.english);
    await tester.tap(find.text(s.checkLink));
    await tester.pumpAndSettle();

    expect(api.lastDetectedUrl, 'https://hdfc-kyc-verify-update-login.xyz');
    expect(find.byType(VerdictCard), findsOneWidget);
    expect(find.text(s.verdictPhishingTitle), findsOneWidget);
  });
}
