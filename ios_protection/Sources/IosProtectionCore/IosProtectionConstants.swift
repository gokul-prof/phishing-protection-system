import Foundation

public enum IosProtectionConstants {
    public static let appGroupIdentifier = "group.com.phishingprotection.ios"
    public static let contentBlockerBundleIdentifier = "com.example.mobileApp.ContentBlocker"
    public static let safariExtensionBundleIdentifier = "com.example.mobileApp.SafariExtension"

    public static let blockerListFileName = "blockerList.json"
    public static let maxContentBlockerRules = 45_000
    public static let maxHistoryEvents = 200
}
