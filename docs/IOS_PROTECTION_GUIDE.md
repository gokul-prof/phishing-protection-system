# Phase 8 – iOS Safari Automatic Protection Guide

## 1. Apple iOS Platform Restrictions (What Is Actually Possible)
- **No System-Wide App/Browser Monitoring**: Ordinary App Store iOS apps are sandboxed and **cannot** inspect websites opened inside third-party apps or non-Safari browsers (such as Chrome on iOS or in-app WebViews).
- **No HTTPS Interception / MITM**: We never install custom root CA certificates or decrypt user HTTPS sessions.
- **Supported iOS Automatic Protection (Safari Only)**:
  1. **Safari Content Blocker (`ContentBlockerExtension`)**: Blocks known malicious phishing domains natively inside WebKit (`action.type = "block"`) before resources load.
  2. **Safari Web Extension (`SafariWebExtension`, Manifest V3)**: Evaluates top-level Safari tab hostnames, displays a non-intrusive Shadow DOM warning banner on suspicious pages, updates the Safari toolbar badge/popup, logs Safari detections to App Groups, and sends local notifications when authorized.
  3. **Manual & QR Checks Everywhere Else**: For links received in SMS, WhatsApp, Mail, or third-party browsers, users paste the link or scan the QR code inside the Flutter **Scan** screen.

## 2. Architecture & App-to-Extension Communication
- **Shared Core (`ios_protection/Package.swift` → `IosProtectionCore`)**:
  - `IosDomainClassifier.swift`: Hostname-only allowlist, blocklist, and suspicious pattern detection.
  - `ContentBlockerRuleBuilder.swift`: Converts synced threats into Apple-compliant `blockerList.json` rules (capped at `45,000` rules, with a non-routable fallback rule when disabled so `SFContentBlockerManager` always validates cleanly).
  - `AppGroupProtectionStore.swift`: Persists settings, `blockerList.json`, counters, and Safari protection history in the App Group (`group.com.phishingprotection.ios`).
- **Host App ↔ Extensions**:
  - Flutter `IosProtectionController` syncs active threats from `GET /api/protection/threats` and sends them over `MethodChannel("com.phishingprotection/ios_protection")` to `IosProtectionBridge.swift`.
  - `IosProtectionBridge` writes `blockerList.json` + settings into the shared App Group and calls `SFContentBlockerManager.reloadContentBlocker(withIdentifier:)`.
  - `SafariWebExtension` communicates with `SafariWebExtensionHandler.swift` using `browser.runtime.sendNativeMessage` and reads/writes the shared App Group store.

## 3. Xcode Integration Steps (macOS Required)
iOS targets and Safari extensions must be compiled with Xcode on macOS:
1. Open `mobile_app/ios/Runner.xcworkspace` in Xcode.
2. Under **Runner → Signing & Capabilities**:
   - Set your Apple Developer **Team** and unique bundle identifier (matching `IosProtectionConstants`, e.g., `com.example.mobileApp`).
   - Add **App Groups** capability with `group.com.phishingprotection.ios` (or replace `Runner.entitlements` with `ios_protection/HostIntegration/Runner.entitlements`).
3. Add the local Swift Package `../../ios_protection` (`IosProtectionCore`) to the **Runner** project (`File → Add Package Dependencies → Add Local...`).
4. Add `ios_protection/HostIntegration/IosProtectionBridge.swift` to the **Runner** target and update `Runner/AppDelegate.swift` from `ios_protection/HostIntegration/AppDelegate.swift`.
5. Create two extension targets in Xcode (`File → New → Target`):
   - **Content Blocker Extension** (`com.example.mobileApp.ContentBlocker`): link `IosProtectionCore`, add App Group `group.com.phishingprotection.ios`, and replace its handler, `blockerList.json`, `Info.plist`, and `.entitlements` from `ios_protection/ContentBlockerExtension/`.
   - **Safari Web Extension** (`com.example.mobileApp.SafariExtension`): link `IosProtectionCore`, add App Group `group.com.phishingprotection.ios`, and copy `SafariWebExtensionHandler.swift`, `Resources/*`, `Info.plist`, and `.entitlements` from `ios_protection/SafariWebExtension/`.
6. Ensure `IPHONEOS_DEPLOYMENT_TARGET` is `15.4`+ on the Safari Web Extension target (or `15.0`+ across targets; MV3 `service_worker` requires iOS 15.4+).

## 4. How Users Enable Safari Extensions on iPhone / iPad
1. Open **Settings → Apps → Safari → Extensions** (on iOS 17 and earlier: **Settings → Safari → Extensions**).
2. Enable **Phishing Blocker** (Content Blocker).
3. Enable **Phishing Protection** (Safari Web Extension) and set website access to **Allow** for **All Websites**.
4. Return to the app → **Home → Safari Protection → Protection details & history** and verify **Content Blocker: Enabled** appears.

## 5. App Store Review Guidelines Compliance
- Explicitly declare Safari-only scope in the app UI and App Store description (never claim monitoring across third-party apps).
- Never collect or transmit full browsing history off-device unnecessarily; Safari detection history stays on-device in the App Group and stores only hostnames, verdict, reason, and timestamp.
- Never alter page forms, inject ads, or harvest credentials; `content.js` renders an isolated closed Shadow DOM warning banner only.

## 6. Testing Guide

### Automated Tests (Cross-Platform + macOS)
1. **Swift Package unit tests** (on macOS):
   ```bash
   cd phishing-protection-system/ios_protection
   swift test
   ```
2. **Safari Web Extension JS unit tests** (Windows / macOS with Node.js):
   ```powershell
   node --test phishing-protection-system/ios_protection/Tests/safari_extension_test.mjs
   ```
3. **Flutter analyzer & widget/unit tests**:
   ```powershell
   cd phishing-protection-system/mobile_app
   flutter analyze
   flutter test
   ```

### iPhone / iOS Simulator Manual Testing
1. Run the FastAPI backend (`uvicorn app.main:app --reload`) and launch the iOS app from Xcode or `flutter run`.
2. Enable **Phishing Blocker** and **Phishing Protection** in **Settings → Safari → Extensions**.
3. Open the app → **Home → Safari Protection**, turn **ON** protection, allow Notifications when prompted, and tap **Update threat list**.
4. Open **Safari** and visit:
   - `http://phishing-test.invalid/` → blocked by `ContentBlockerExtension` before page load.
   - `http://paypal-secure-login-verify.xyz/` → Safari Web Extension shows the warning badge (`?`), displays the top warning banner (when reachable) / local notification, and records the domain in **History → Auto protection**.
5. Tap the Safari **AA / Extensions → Phishing Protection** toolbar popup to verify live status and counters.
