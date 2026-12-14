import Foundation

public struct ContentBlockerRule: Codable, Equatable {
    public struct Trigger: Codable, Equatable {
        public let urlFilter: String
        public let urlFilterIsCaseSensitive: Bool

        enum CodingKeys: String, CodingKey {
            case urlFilter = "url-filter"
            case urlFilterIsCaseSensitive = "url-filter-is-case-sensitive"
        }

        public init(urlFilter: String, urlFilterIsCaseSensitive: Bool = false) {
            self.urlFilter = urlFilter
            self.urlFilterIsCaseSensitive = urlFilterIsCaseSensitive
        }
    }

    public struct Action: Codable, Equatable {
        public let type: String

        public init(type: String) {
            self.type = type
        }
    }

    public let trigger: Trigger
    public let action: Action

    public init(trigger: Trigger, action: Action) {
        self.trigger = trigger
        self.action = action
    }
}

/// Generates Apple Safari Content Blocker JSON rules from synced phishing domains.
public enum ContentBlockerRuleBuilder {
    /// Apple requires at least one valid rule in blockerList.json.
    /// When protection is disabled or blocklist is empty, emit a non-routable RFC 2606 rule.
    private static let placeholderDisabledRule = ContentBlockerRule(
        trigger: .init(urlFilter: "^https?://phishing-protection-disabled\\.invalid[:/]"),
        action: .init(type: "block")
    )

    public static func escapeHostForUrlFilter(_ host: String) -> String {
        let escaped = NSRegularExpression.escapedPattern(for: host)
        return escaped
    }

    public static func buildRules(
        blockedHosts: [String],
        allowlistedHosts: Set<String>,
        enabled: Bool,
        blockPhishing: Bool,
        limit: Int = IosProtectionConstants.maxContentBlockerRules
    ) -> [ContentBlockerRule] {
        guard enabled, blockPhishing else {
            return [placeholderDisabledRule]
        }

        var seen = Set<String>()
        var combined: [String] = []

        for raw in IosProtectionConstants.defaultBlockedOrder + blockedHosts {
            let host = IosDomainClassifier.normalizeHost(raw)
            guard !host.isEmpty,
                  host.contains("."),
                  !IosDomainClassifier.coreSafeHosts.contains(host),
                  !allowlistedHosts.contains(host),
                  !seen.contains(host) else {
                continue
            }
            seen.insert(host)
            combined.append(host)
            if combined.count >= limit {
                break
            }
        }

        if combined.isEmpty {
            return [placeholderDisabledRule]
        }

        return combined.map { host in
            let escaped = escapeHostForUrlFilter(host)
            return ContentBlockerRule(
                trigger: .init(urlFilter: "^https?://([^/]+\\.)?\(escaped)([:/]|$)"),
                action: .init(type: "block")
            )
        }
    }

    public static func encodeRulesJSON(
        blockedHosts: [String],
        allowlistedHosts: Set<String>,
        enabled: Bool,
        blockPhishing: Bool
    ) throws -> Data {
        let rules = buildRules(
            blockedHosts: blockedHosts,
            allowlistedHosts: allowlistedHosts,
            enabled: enabled,
            blockPhishing: blockPhishing
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(rules)
    }
}

private extension IosProtectionConstants {
    static let defaultBlockedOrder: [String] = Array(IosDomainClassifier.defaultTestBlockedHosts).sorted()
}
