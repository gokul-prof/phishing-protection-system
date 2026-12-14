import Flutter
import Foundation
import IosProtectionCore
import SafariServices
import UIKit
import UserNotifications

/// Bridges Flutter (com.phishingprotection/ios_protection) to App Groups,
/// Safari Content Blocker reload APIs, and local notification permissions on iOS.
public final class IosProtectionBridge: NSObject, FlutterPlugin {
    private static let channelName = "com.phishingprotection/ios_protection"
    private let store = AppGroupProtectionStore()

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
        let instance = IosProtectionBridge()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "getStatus":
            buildStatusMap { map in
                result(map)
            }

        case "setEnabled":
            let args = call.arguments as? [String: Any]
            let enabled = args?["enabled"] as? Bool ?? false
            var settings = store.loadSettings()
            settings.enabled = enabled
            saveAndReload(settings: settings, result: result)

        case "updatePreferences":
            let args = call.arguments as? [String: Any]
            var settings = store.loadSettings()
            if let block = args?["blockPhishing"] as? Bool {
                settings.blockPhishing = block
            }
            if let notify = args?["notifySuspicious"] as? Bool {
                settings.notifySuspicious = notify
            }
            saveAndReload(settings: settings, result: result)

        case "updateBlocklist":
            let args = call.arguments as? [String: Any]
            var settings = store.loadSettings()
            settings.blockedHosts = args?["blockedHosts"] as? [String] ?? []
            settings.allowlistedHosts = args?["allowlistedHosts"] as? [String] ?? []
            settings.lastSyncMs = Int64(Date().timeIntervalSince1970 * 1000)
            saveAndReload(settings: settings, result: result)

        case "requestNotificationPermission":
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                DispatchQueue.main.async {
                    result(granted)
                }
            }

        case "getHistory":
            result(store.getEvents().map { $0.toDictionary() })

        case "clearHistory":
            store.clearHistory()
            buildStatusMap { map in
                result(map)
            }

        case "openAppSettings":
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url, options: [:]) { ok in
                    result(ok)
                }
            } else {
                result(false)
            }

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func saveAndReload(settings: IosProtectionSettings, result: @escaping FlutterResult) {
        do {
            _ = try store.saveSettings(settings)
        } catch {
            result(
                FlutterError(
                    code: "APP_GROUP_WRITE_FAILED",
                    message: error.localizedDescription,
                    details: nil
                )
            )
            return
        }

        SFContentBlockerManager.reloadContentBlocker(
            withIdentifier: IosProtectionConstants.contentBlockerBundleIdentifier
        ) { [weak self] _ in
            guard let self else {
                DispatchQueue.main.async { result([:]) }
                return
            }
            self.buildStatusMap { map in
                result(map)
            }
        }
    }

    private func buildStatusMap(completion: @escaping ([String: Any?]) -> Void) {
        let group = DispatchGroup()
        var contentBlockerEnabled = false
        var hasNotificationPermission = false

        group.enter()
        SFContentBlockerManager.getStateOfContentBlocker(
            withIdentifier: IosProtectionConstants.contentBlockerBundleIdentifier
        ) { state, _ in
            contentBlockerEnabled = state?.isEnabled ?? false
            group.leave()
        }

        group.enter()
        UNUserNotificationCenter.current().getNotificationSettings { notifSettings in
            hasNotificationPermission =
                notifSettings.authorizationStatus == .authorized ||
                notifSettings.authorizationStatus == .provisional
            group.leave()
        }

        group.notify(queue: .main) { [store] in
            let settings = store.loadSettings()
            let counters = store.getCounters()
            completion([
                "supported": true,
                "enabled": settings.enabled,
                "contentBlockerEnabled": contentBlockerEnabled,
                "hasNotificationPermission": hasNotificationPermission,
                "blockPhishing": settings.blockPhishing,
                "notifySuspicious": settings.notifySuspicious,
                "inspectedCount": counters.inspected,
                "blockedCount": counters.blocked,
                "warnedCount": counters.warned,
                "blocklistCount": settings.blockedHosts.count + IosDomainClassifier.defaultTestBlockedHosts.count,
                "lastSyncMs": settings.lastSyncMs,
            ])
        }
    }
}
