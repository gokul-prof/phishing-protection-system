import Foundation

public struct IosProtectionSettings: Codable, Equatable {
    public var enabled: Bool
    public var blockPhishing: Bool
    public var notifySuspicious: Bool
    public var blockedHosts: [String]
    public var allowlistedHosts: [String]
    public var lastSyncMs: Int64

    public init(
        enabled: Bool = false,
        blockPhishing: Bool = true,
        notifySuspicious: Bool = true,
        blockedHosts: [String] = [],
        allowlistedHosts: [String] = [],
        lastSyncMs: Int64 = 0
    ) {
        self.enabled = enabled
        self.blockPhishing = blockPhishing
        self.notifySuspicious = notifySuspicious
        self.blockedHosts = blockedHosts
        self.allowlistedHosts = allowlistedHosts
        self.lastSyncMs = lastSyncMs
    }
}

public struct IosProtectionEvent: Codable, Equatable {
    public let domain: String
    public let action: String // "blocked" | "warned"
    public let reason: String
    public let timestampMs: Int64

    public init(domain: String, action: String, reason: String, timestampMs: Int64) {
        self.domain = domain
        self.action = action
        self.reason = reason
        self.timestampMs = timestampMs
    }

    public func toDictionary() -> [String: Any] {
        [
            "domain": domain,
            "action": action,
            "reason": reason,
            "timestampMs": timestampMs,
        ]
    }
}

/// App Group shared storage bridging the Flutter host app, Content Blocker, and Safari Web Extension.
public final class AppGroupProtectionStore {
    private let defaults: UserDefaults
    private let containerDirectory: URL?
    private let lock = NSLock()

    private enum Keys {
        static let settingsJSON = "ios_protection_settings_json"
        static let historyJSON = "ios_protection_history_json"
        static let inspectedCount = "ios_protection_inspected_count"
        static let blockedCount = "ios_protection_blocked_count"
        static let warnedCount = "ios_protection_warned_count"
    }

    public init(
        appGroupIdentifier: String = IosProtectionConstants.appGroupIdentifier,
        containerOverride: URL? = nil,
        defaultsOverride: UserDefaults? = nil
    ) {
        self.defaults = defaultsOverride ?? UserDefaults(suiteName: appGroupIdentifier) ?? .standard
        self.containerDirectory = containerOverride ?? FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupIdentifier
        )
    }

    public func loadSettings() -> IosProtectionSettings {
        lock.lock()
        defer { lock.unlock() }
        guard let data = defaults.data(forKey: Keys.settingsJSON),
              let decoded = try? JSONDecoder().decode(IosProtectionSettings.self, from: data) else {
            return IosProtectionSettings()
        }
        return decoded
    }

    @discardableResult
    public func saveSettings(_ settings: IosProtectionSettings) throws -> URL? {
        lock.lock()
        defer { lock.unlock() }
        let encoded = try JSONEncoder().encode(settings)
        defaults.set(encoded, forKey: Keys.settingsJSON)
        defaults.synchronize()
        return try writeBlockerRulesLocked(settings: settings)
    }

    public func blockerListFileURL() -> URL? {
        containerDirectory?.appendingPathComponent(IosProtectionConstants.blockerListFileName)
    }

    private func writeBlockerRulesLocked(settings: IosProtectionSettings) throws -> URL? {
        guard let url = blockerListFileURL() else { return nil }
        let data = try ContentBlockerRuleBuilder.encodeRulesJSON(
            blockedHosts: settings.blockedHosts,
            allowlistedHosts: Set(settings.allowlistedHosts),
            enabled: settings.enabled,
            blockPhishing: settings.blockPhishing
        )
        try data.write(to: url, options: .atomic)
        return url
    }

    public func recordInspected() {
        lock.lock()
        defer { lock.unlock() }
        let current = defaults.integer(forKey: Keys.inspectedCount)
        defaults.set(current + 1, forKey: Keys.inspectedCount)
    }

    public func recordEvent(
        domain: String,
        action: String,
        reason: String,
        timestampMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        lock.lock()
        defer { lock.unlock() }

        if action == "blocked" {
            defaults.set(defaults.integer(forKey: Keys.blockedCount) + 1, forKey: Keys.blockedCount)
        } else if action == "warned" {
            defaults.set(defaults.integer(forKey: Keys.warnedCount) + 1, forKey: Keys.warnedCount)
        }

        var events = readEventsLocked()
        if let newest = events.first,
           newest.domain == domain,
           newest.action == action,
           (timestampMs - newest.timestampMs) >= 0,
           (timestampMs - newest.timestampMs) <= 5_000 {
            return
        }

        events.insert(
            IosProtectionEvent(domain: domain, action: action, reason: reason, timestampMs: timestampMs),
            at: 0
        )
        if events.count > IosProtectionConstants.maxHistoryEvents {
            events = Array(events.prefix(IosProtectionConstants.maxHistoryEvents))
        }
        if let data = try? JSONEncoder().encode(events) {
            defaults.set(data, forKey: Keys.historyJSON)
        }
        defaults.synchronize()
    }

    public func getEvents() -> [IosProtectionEvent] {
        lock.lock()
        defer { lock.unlock() }
        return readEventsLocked()
    }

    public func getCounters() -> (inspected: Int, blocked: Int, warned: Int) {
        lock.lock()
        defer { lock.unlock() }
        return (
            defaults.integer(forKey: Keys.inspectedCount),
            defaults.integer(forKey: Keys.blockedCount),
            defaults.integer(forKey: Keys.warnedCount)
        )
    }

    public func clearHistory() {
        lock.lock()
        defer { lock.unlock() }
        defaults.removeObject(forKey: Keys.historyJSON)
        defaults.set(0, forKey: Keys.inspectedCount)
        defaults.set(0, forKey: Keys.blockedCount)
        defaults.set(0, forKey: Keys.warnedCount)
        defaults.synchronize()
    }

    private func readEventsLocked() -> [IosProtectionEvent] {
        guard let data = defaults.data(forKey: Keys.historyJSON),
              let decoded = try? JSONDecoder().decode([IosProtectionEvent].self, from: data) else {
            return []
        }
        return decoded
    }
}
