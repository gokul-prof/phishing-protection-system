import XCTest
@testable import IosProtectionCore

final class IosProtectionCoreTests: XCTestCase {
    func testClassifierAllowsSafeAndAdminOverrides() {
        let blocked: Set<String> = ["evil.example", "safe-bank.example"]
        let allowlisted: Set<String> = ["safe-bank.example"]

        XCTAssertEqual(
            IosDomainClassifier.classify(
                rawDomain: "google.com",
                blockedHosts: blocked,
                allowlistedHosts: allowlisted
            ).verdict,
            .allowed
        )
        XCTAssertEqual(
            IosDomainClassifier.classify(
                rawDomain: "safe-bank.example",
                blockedHosts: blocked,
                allowlistedHosts: allowlisted
            ).verdict,
            .allowed
        )
    }

    func testClassifierBlocksSubdomainsAndDetectsSuspiciousLures() {
        let blocked: Set<String> = ["evil-phish.example"]
        XCTAssertEqual(
            IosDomainClassifier.classify(
                rawDomain: "login.evil-phish.example",
                blockedHosts: blocked,
                allowlistedHosts: []
            ).verdict,
            .blocked
        )
        XCTAssertEqual(
            IosDomainClassifier.classify(
                rawDomain: "paypal-secure-login-verify.xyz",
                blockedHosts: [],
                allowlistedHosts: []
            ).verdict,
            .suspicious
        )
        XCTAssertEqual(
            IosDomainClassifier.classify(
                rawDomain: "accounts.google.com",
                blockedHosts: [],
                allowlistedHosts: []
            ).verdict,
            .allowed
        )
    }

    func testContentBlockerRuleBuilderRespectsEnabledAndAllowlist() throws {
        let disabledRules = ContentBlockerRuleBuilder.buildRules(
            blockedHosts: ["evil.example"],
            allowlistedHosts: [],
            enabled: false,
            blockPhishing: true
        )
        XCTAssertEqual(disabledRules.count, 1)
        XCTAssertTrue(disabledRules[0].trigger.urlFilter.contains("disabled\\.invalid"))

        let enabledRules = ContentBlockerRuleBuilder.buildRules(
            blockedHosts: ["evil.example", "safe.example"],
            allowlistedHosts: ["safe.example"],
            enabled: true,
            blockPhishing: true
        )
        let filters = enabledRules.map(\.trigger.urlFilter)
        XCTAssertTrue(filters.contains { $0.contains("evil\\.example") })
        XCTAssertFalse(filters.contains { $0.contains("safe\\.example") })
    }

    func testAppGroupStorePersistsSettingsBlockerFileAndDeduplicatedEvents() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let suiteName = "test.ios.protection.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = AppGroupProtectionStore(
            appGroupIdentifier: suiteName,
            containerOverride: tempDir,
            defaultsOverride: defaults
        )

        let settings = IosProtectionSettings(
            enabled: true,
            blockPhishing: true,
            notifySuspicious: true,
            blockedHosts: ["evil-phish.example"],
            allowlistedHosts: [],
            lastSyncMs: 1_700_000_000_000
        )
        let blockerURL = try store.saveSettings(settings)
        XCTAssertNotNil(blockerURL)
        XCTAssertEqual(store.loadSettings(), settings)

        let blockerData = try Data(contentsOf: blockerURL!)
        let decodedRules = try JSONDecoder().decode([ContentBlockerRule].self, from: blockerData)
        XCTAssertTrue(decodedRules.contains { $0.trigger.urlFilter.contains("evil-phish\\.example") })

        store.recordInspected()
        store.recordEvent(domain: "evil-phish.example", action: "blocked", reason: "Blocklist", timestampMs: 1_000)
        store.recordEvent(domain: "evil-phish.example", action: "blocked", reason: "Blocklist", timestampMs: 2_000)
        XCTAssertEqual(store.getEvents().count, 1)
        XCTAssertEqual(store.getCounters().blocked, 2)

        store.clearHistory()
        XCTAssertTrue(store.getEvents().isEmpty)
        XCTAssertEqual(store.getCounters().blocked, 0)
    }
}
