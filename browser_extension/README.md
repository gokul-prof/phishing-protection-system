# PhishGuard AI Browser Extension (Chrome / Edge MV3)

Manifest V3 extension providing automatic Chrome browsing watching (`webNavigation.onBeforeNavigate` & `onHistoryStateUpdated`), declarative domain blocking (`declarativeNetRequest`), passive login-form DOM checks (`content.js`), and automatic FastAPI backend ML + history/alert sync.

## Features
- **Auto-Watch Mode (Default On when connected)**: Automatically strips private query/fragment parameters (`?token=...`, `#...`), runs local heuristics + backend `/api/detect` ML checks on visited sites (with 120s per-URL cooldown), and skips localhost/dashboard URLs.
- **Search Bar URL Detection**: When you search a URL or domain in Chrome (`google.com/search`, `bing.com`, `duckduckgo.com`, `search.yahoo.com`), extracts only that URL/domain (never plain text searches), scans it automatically, displays an in-page warning banner for dangerous results, and syncs it to App History/Alerts.
- **Instant Blocking & App Sync**: Blocks known threat-feed and high-risk phishing URLs with `blocked.html` and reports blocked/warned events to `POST /api/protection/events` (`source: "chrome_extension"`) so detections appear in both the Web Dashboard and Mobile App History/Alerts.
- **Extension Device Registration**: Registers `"Google Chrome Extension"` (`platform: "extension"`) on account connection and surfaces `401` session-expiry badge `"!"` if re-login is needed.

## Load in Chrome / Edge
1. Start backend on `http://127.0.0.1:8000`.
2. Open `chrome://extensions` or `edge://extensions` -> Enable **Developer mode** -> **Load unpacked** -> select `browser_extension`.
3. Click the **PhishGuard AI** toolbar icon and sign in via **Connect Account** (keep **Auto-watch Chrome browsing -> App** enabled).

## Test
```powershell
node --test "c:\Users\ADMIN\Downloads\phishing-protection-system-phase1 - Copy\phishing-protection-system\browser_extension\tests\extension.test.mjs"
```
