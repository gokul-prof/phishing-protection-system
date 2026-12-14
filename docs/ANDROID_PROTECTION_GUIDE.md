# Phase 7 – Android Automatic Background Protection Guide

## 1. How It Works (No HTTPS Interception / No MITM)
1. **User-Consented Local VPN (`PhishingVpnService`)**:
   - Configures a virtual TUN interface (`10.120.0.1/32`) with local DNS server `10.120.0.2`.
   - Routes **only** `10.120.0.2/32` into the TUN interface (never `0.0.0.0/0`), and excludes the app itself via `addDisallowedApplication`.
   - Normal HTTPS (`443`), HTTP (`80`), video, messaging, and banking traffic stays directly on the device's Wi-Fi/cellular network for minimal battery drain and zero private traffic inspection.
   - Only DNS UDP port `53` lookups pass through `PhishingVpnService`, where `DomainThreatClassifier` matches the queried domain locally against:
     - Core safe infrastructure & backend-synced admin false-positive overrides (`allowlistedHosts`),
     - Synced active phishing domains from `GET /api/protection/threats` + built-in test domains (`phishing-test.invalid`, `demo-phishing-site.invalid`),
     - Domain-level suspicious heuristics (brand-impersonation + security lure tokens, suspicious multi-hyphen security domains, punycode + security lures).
   - **Blocking (`BLOCKED`)**: Replies locally with RFC 1035 `NXDOMAIN` (`RCODE = 3`), preventing the destination from resolving, records an on-device event, and shows a high-priority security alert notification.
   - **Suspicious (`SUSPICIOUS`)**: Forwards the DNS lookup to the upstream DNS server (`protect()`ed `DatagramSocket`) so browsing continues, while posting a warning notification and recording the event.

## 2. DNS/Domain Detection vs. Full URL & Page-Content Detection
| Capability | Android `VpnService` (DNS-only) | In-App Scanner / Browser Extension |
|---|---|---|
| Sees queried domain name (`example.com`) | Yes (across apps & browsers) | Yes |
| Sees full URL path & query (`/login?id=...`) | **No** (encrypted inside HTTPS) | Yes (user paste/QR or Browser MV3 APIs) |
| Intercepts HTTPS / installs root CA | **Never** | **Never** |
| Inspects page login forms / HTML | **No** | Supported via isolated inspection / Browser Extension |

When users receive a suspicious full URL (for example on a shared hosting domain), they should inspect it in the Flutter **Scan** screen (or via the Chrome/Edge **Browser Extension** on desktop).

## 3. Permissions & Foreground Service Requirements
- **VPN Consent (`android.net.VpnService`)**: Android displays a system connection dialog via `VpnService.prepare(context)` before any VPN can start. Our app first explains what the local VPN does before launching the system dialog. Only one VPN app can be active on Android at a time.
- **Notifications (`POST_NOTIFICATIONS`, Android 13+ / API 33+)**: Requested at runtime so high-priority phishing/suspicious domain alerts and the active foreground status notification can appear.
- **Foreground Service (`FOREGROUND_SERVICE` & `FOREGROUND_SERVICE_SPECIAL_USE`, Android 14+ / API 34+)**: Android requires active background VPN/protection services to display an ongoing notification (`phishing_protection_status`) with a quick **Stop** action and a `PROPERTY_SPECIAL_USE_FGS_SUBTYPE` declaration in `AndroidManifest.xml`.

## 4. Android Version & Device Compatibility
- **Minimum Supported**: Android 7.0 (API 24) through Android 16 (targetSdk 36).
- **Android 9+ Private DNS (DNS-over-TLS)**: If the user enables **Private DNS** (`dns.google`, Cloudflare `1dot1dot1dot1`, etc.), Android sends DNS over encrypted TCP port `853` and bypasses local VPN DNS servers. The app detects `LinkProperties.isPrivateDnsActive` and warns the user clearly in the **Automatic Protection** screen.
- **OEM Battery Optimization (Xiaomi MIUI / HyperOS, Oppo, Vivo, Samsung)**: Keep battery saver unrestricted for the app if the OS aggressively kills background services, although `START_STICKY` + foreground service keeps normal DNS monitoring resilient.

## 5. Testing Guide

### Automated Tests (PC)
1. **Backend tests**:
   ```powershell
   cd phishing-protection-system\backend
   .\venv\Scripts\python.exe -m pytest tests
   ```
2. **Android Kotlin unit tests** (packet parsing, checksums, DNS `NXDOMAIN` replies, domain classification):
   ```powershell
   cd phishing-protection-system\mobile_app\android
   $env:JAVA_HOME="C:\Program Files\Android\Android Studio\jbr"
   $env:ANDROID_HOME="$env:LOCALAPPDATA\Android\Sdk"
   .\gradlew.bat :android_protection:testDebugUnitTest --no-daemon
   ```
3. **Flutter analysis & widget tests**:
   ```powershell
   cd phishing-protection-system\mobile_app
   flutter analyze
   flutter test
   ```

### Real-Device Manual Testing (`adb` + Phone)
1. Start the backend (`uvicorn app.main:app --reload`) and run `adb reverse tcp:8000 tcp:8000`, then launch with `flutter run`.
2. Log in and open **Home → Protection details & history**.
3. Tap **Turn on protection** → verify the pre-consent explanation dialog appears → tap **Continue** → accept Notification permission and Android's VPN **Connection request** dialog.
4. Verify the persistent **Phishing Protection Active** foreground notification appears in the status bar with a **Stop** button.
5. Check whether the **Private DNS** warning banner appears; if Private DNS is enabled on your phone, temporarily set **Settings → Network & internet / Connection & sharing → Private DNS → Off** so Chrome/browser queries route via the local DNS VPN. Also ensure **Chrome → Settings → Privacy and security → Use secure DNS** is **Off** so Chrome does not bypass the Android VPN DNS over DNS-over-HTTPS (DoH).
6. **Test Blocking (Safe Offline Test Domain)**:
   - Open Chrome's top URL bar, type `http://phishing-test.invalid/` (with trailing `/`), and tap the **globe/URL suggestion** (not a Google Search magnifying glass suggestion).
   - Expected: Chrome immediately fails to resolve (`ERR_NAME_NOT_RESOLVED` due to `NXDOMAIN`), the **Blocked** counter increments, a high-priority notification **"Blocked phishing domain"** fires, and `phishing-test.invalid` appears in **On-device protection history**.
7. **Test Suspicious Domain Warning**:
   - Visit `http://paypal-secure-login-verify.xyz` in Chrome (or trigger a lookup for a suspicious non-existent domain).
   - Expected: A **"Suspicious domain warning"** notification appears and the **Warned** counter increments.
8. **Test Backend Threat Blocklist Sync**:
   - Scan a phishing-style URL in the **Scan** tab (which adds its host to `threat_database` on the backend), then tap **Update threat list** in **Automatic Protection** → verify the cached domain count increases and that host is now blocked at DNS level when visited.
9. **Test Stop & Revoke**:
   - Tap **Stop** in the persistent notification (or **Turn off protection** in the app) → verify status updates cleanly to **Off**.
