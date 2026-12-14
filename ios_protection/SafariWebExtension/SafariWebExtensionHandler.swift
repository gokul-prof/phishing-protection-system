import Foundation
import IosProtectionCore
import SafariServices
import UserNotifications

/// Native messaging handler for the Safari Web Extension.
/// Shares threat lists, protection toggles, and Safari detection history via App Groups.
class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    private static let alertCooldownSeconds: TimeInterval = 30
    private static var lastAlertByDomain: [String: Date] = [:]
    private static let alertLock = NSLock()

    func beginRequest(with context: NSExtensionContext) {
        let request = context.inputItems.first as? NSExtensionItem
        let message = request?.userInfo?[SFExtensionMessageKey] as? [String: Any]
        let type = message?["type"] as? String ?? "getStatus"

        let store = AppGroupProtectionStore()
        let responsePayload: [String: Any]

        switch type {
        case "checkDomain":
            responsePayload = handleCheckDomain(message: message, store: store)
        case "recordDetection":
            responsePayload = handleRecordDetection(message: message, store: store)
        default:
            responsePayload = buildStatusPayload(store: store)
        }

        let response = NSExtensionItem()
        response.userInfo = [SFExtensionMessageKey: responsePayload]
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }

    private func handleCheckDomain(
        message: [String: Any]?,
        store: AppGroupProtectionStore
    ) -> [String: Any] {
        let domain = message?["domain"] as? String ?? ""
        let settings = store.loadSettings()

        guard settings.enabled else {
            return [
                "enabled": false,
                "verdict": "allowed",
                "reason": "Protection paused",
                "domain": domain,
            ]
        }

        store.recordInspected()
        let result = IosDomainClassifier.classify(
            rawDomain: domain,
            blockedHosts: Set(settings.blockedHosts),
            allowlistedHosts: Set(settings.allowlistedHosts)
        )

        var effectiveVerdict = result.verdict
        if result.verdict == .blocked && !settings.blockPhishing {
            effectiveVerdict = settings.notifySuspicious ? .suspicious : .allowed
        } else if result.verdict == .suspicious && !settings.notifySuspicious {
            effectiveVerdict = .allowed
        }

        if effectiveVerdict == .blocked {
            store.recordEvent(domain: result.domain, action: "blocked", reason: result.reason)
            scheduleThreatAlert(domain: result.domain, blocked: true, reason: result.reason)
        } else if effectiveVerdict == .suspicious {
            store.recordEvent(domain: result.domain, action: "warned", reason: result.reason)
            scheduleThreatAlert(domain: result.domain, blocked: false, reason: result.reason)
        }

        return [
            "enabled": true,
            "domain": result.domain,
            "verdict": effectiveVerdict.rawValue,
            "reason": result.reason,
        ]
    }

    private func handleRecordDetection(
        message: [String: Any]?,
        store: AppGroupProtectionStore
    ) -> [String: Any] {
        let domain = message?["domain"] as? String ?? ""
        let action = message?["action"] as? String ?? "warned"
        let reason = message?["reason"] as? String ?? "Safari extension check"
        if !domain.isEmpty {
            store.recordEvent(domain: domain, action: action, reason: reason)
        }
        return buildStatusPayload(store: store)
    }

    private func buildStatusPayload(store: AppGroupProtectionStore) -> [String: Any] {
        let settings = store.loadSettings()
        let counters = store.getCounters()
        return [
            "enabled": settings.enabled,
            "blockPhishing": settings.blockPhishing,
            "notifySuspicious": settings.notifySuspicious,
            "inspectedCount": counters.inspected,
            "blockedCount": counters.blocked,
            "warnedCount": counters.warned,
            "blocklistCount": settings.blockedHosts.count + IosDomainClassifier.defaultTestBlockedHosts.count,
            "lastSyncMs": settings.lastSyncMs,
        ]
    }

    private func scheduleThreatAlert(domain: String, blocked: Bool, reason: String) {
        let now = Date()
        Self.alertLock.lock()
        if let prev = Self.lastAlertByDomain[domain],
           now.timeIntervalSince(prev) < Self.alertCooldownSeconds {
            Self.alertLock.unlock()
            return
        }
        Self.lastAlertByDomain[domain] = now
        Self.alertLock.unlock()

        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized ||
                  settings.authorizationStatus == .provisional else {
                return
            }
            let content = UNMutableNotificationContent()
            content.title = blocked ? "Blocked phishing site in Safari" : "Suspicious site in Safari"
            content.body = blocked
                ? "\(domain) is on your phishing blocklist (\(reason))."
                : "\(domain) looks suspicious (\(reason)). Do not enter sensitive details."
            content.sound = .default

            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.2, repeats: false)
            let req = UNNotificationRequest(
                identifier: "phish-safari-\(domain)",
                content: content,
                trigger: trigger
            )
            center.add(req, withCompletionHandler: nil)
        }
    }
}
