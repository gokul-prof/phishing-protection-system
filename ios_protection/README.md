# iOS Safari Automatic Protection (Phase 8)

This module (`ios_protection/`) implements Apple-compliant Safari phishing protection using Swift, Safari Content Blocker APIs, Safari Web Extensions (Manifest V3), and App Groups.

## Module Structure
- `Package.swift` — Swift Package (`IosProtectionCore`) shared across the iOS host app and both extensions.
- `Sources/IosProtectionCore/`
  - `IosProtectionConstants.swift` — App Group (`group.com.phishingprotection.ios`) and bundle identifiers.
  - `IosDomainClassifier.swift` — Hostname-only phishing blocklist & heuristic classifier.
  - `ContentBlockerRuleBuilder.swift` — Generates WebKit Content Blocker `blockerList.json` rules.
  - `AppGroupProtectionStore.swift` — Thread-safe App Group storage for settings, `blockerList.json`, counters, and Safari detection history.
- `ContentBlockerExtension/` — Blocks known phishing domains natively in Safari before page load.
- `SafariWebExtension/` — Manifest V3 Safari Web Extension showing warnings on suspicious domains, updating the toolbar popup/badge, and communicating with `SafariWebExtensionHandler.swift`.
- `HostIntegration/` — `IosProtectionBridge.swift`, `AppDelegate.swift`, and `Runner.entitlements` for connecting to Flutter.
- `Tests/` — Swift `XCTest` suite (`IosProtectionCoreTests.swift`) and Node.js JS tests (`safari_extension_test.mjs`).

See [IOS_PROTECTION_GUIDE.md](../docs/IOS_PROTECTION_GUIDE.md) for Apple platform restrictions, Xcode extension target setup, App Store compliance, and testing steps.
