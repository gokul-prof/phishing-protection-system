# AI-Based Phishing Website Detection & Automatic Protection System — Final Project Report

## 1. Project Abstract
Phishing attacks exploit social engineering, deceptive lookalike domains, fake login portals, and short-lived malicious infrastructure to steal user credentials and financial data. Traditional blocklist-only security tools struggle to detect zero-day phishing URLs that have not yet been reported, while invasive HTTPS proxy interceptors introduce severe privacy risks and violate mobile operating system security boundaries.

This project delivers a production-oriented, cross-platform **AI-Based Phishing Website Detection & Automatic Protection System** (`PhishGuard AI`). It combines:
- A domain-leakage-free **XGBoost** machine learning classifier trained on 26 URL-string features (`ROC-AUC 0.9455`, operating threshold `0.78` with `4.07%` test false-positive rate).
- Real-time threat intelligence synchronization (**URLhaus**, configurable **PhishTank**, and admin-reviewed overrides).
- An isolated, SSRF-hardened **`inspection_worker`** microservice for DNS, TLS certificate, RDAP domain age, redirect chain, and passive HTML form inspection (`256 KB` cap, zero JavaScript execution).
- Platform-honest automatic protection modules: a user-consented Kotlin **DNS-only `VPNService`** on Android (no HTTPS MITM), **Safari Content Blocker + Web Extension** on iOS, a **Manifest V3 Chrome/Edge Browser Extension** (full-URL navigation monitoring, search-bar URL inspection, and DOM login-form warnings), a **Flutter** mobile app (English, Tamil, Tanglish, QR scanner, voice alerts, PDF reports), and a **React + TypeScript** Web Dashboard & Admin Panel backed by **FastAPI** and **MySQL**.

---

## 2. Problem Statement
1. Zero-day phishing domains frequently evade static blocklists during the critical initial hours of an attack campaign.
2. Users receive deceptive links across SMS, email, messaging apps, QR codes, and web search results, making manual verification slow and error-prone.
3. Many proposed mobile security tools falsely claim system-wide HTTPS URL inspection without root access or MITM certificates, compromising privacy and failing Android/iOS platform policies.
4. Security teams need auditable model updates, false-positive override governance, and safe rollback mechanisms instead of uncontrolled model replacement.

---

## 3. Existing System & Limitations
| Existing Approach | Key Limitations |
|---|---|
| Static Browser Blocklists | Cannot classify newly generated URLs until reported and propagated. |
| Manual URL Checkers | Require users to manually copy/paste every link; no background protection. |
| HTTPS MITM Proxies on Mobile | Break certificate pinning, decrypt private banking/health sessions, and fail App Store/Play Store rules. |
| Unverified Auto-Retraining | Can silently degrade precision/recall or spike false positives in production. |

---

## 4. Proposed System & Realistic Platform Capabilities
The proposed platform enforces **defense-in-depth** while strictly respecting OS boundaries:

| Platform | Automatic Capability | Explicit Platform Boundary |
|---|---|---|
| **Android (`android_protection/`)** | User-consented DNS-only `VPNService` (`10.120.0.2/32`) blocks known/suspicious domains (`NXDOMAIN`) across apps/browsers and warns via notifications. | Sees queried hostnames only; never intercepts HTTPS payloads or full paths. Warns users if Private DNS (DoT) bypasses VPN DNS. |
| **iOS (`ios_protection/`)** | Native Safari Content Blocker (`blockerList.json`) + Safari Web Extension MV3 via App Groups. | Scoped strictly to Safari (Apple sandbox prevents cross-app/third-party browser monitoring). |
| **Chrome / Edge (`browser_extension/`)** | MV3 `webNavigation` + `declarativeNetRequest` + search-query URL check + Shadow DOM login-form warning + auto-sync to backend app. | Runs within explicit browser extension host permissions; strips `?query`/`#fragment` before backend calls. |
| **Isolated Worker (`inspection_worker/`)** | Performs active DNS, TLS, RDAP, redirect, and passive HTML checks (`256 KB` limit) outside the backend. | Blocks private/link-local/loopback CIDRs (`SSRF`), pins resolved IPs, caps redirects at 3 hops, and runs zero JavaScript. |

---

## 5. System Architecture

```mermaid
flowchart TD
    U["User Devices"] --> AND["Android Kotlin VPNService (DNS-Only)"]
    U --> IOS["iOS Safari Web & Content Blocker Extensions"]
    U --> EXT["Chrome / Edge MV3 Extension"]
    U --> MOB["Flutter Mobile App (Android / iOS)"]
    U --> WEB["React + TypeScript Web Dashboard & Admin Panel"]

    AND -->|"Sync Blocklist / Report Blocked Domains"| API["FastAPI Backend (/api)"]
    IOS -->|"App Group Sync / Safari Events"| API
    EXT -->|"Auto-Watch / Search URL / Form Alerts"| API
    MOB -->|"QR / Link / SMS / PDF / Alerts"| API
    WEB -->|"HTTPS / Reverse Proxy (Nginx)"| API

    API --> TI["Threat Intelligence & False-Positive Overrides"]
    API --> ML["XGBoost Prediction Service (26 URL Features)"]
    API --> DB[("MySQL 8 Database (13 Tables)")]
    API -->|"X-Inspector-Token (Internal Net)"| IW["Isolated Inspection Worker (:8001)"]
    IW -->|"SSRF-Guarded IP-Pinned Fetch"| EXT_NET["Target DNS / TLS / RDAP / Passive HTML"]
```

---

## 6. Data Flow Diagram (DFD)

```mermaid
flowchart LR
    User(["User / Browser / Mobile"]) -->|"1. URL / SMS / Domain Event"| API["FastAPI Risk Engine"]
    API -->|"2. Check Popular Allowlist & Overrides"| DB[("MySQL threat_database")]
    API -->|"3. Extract 26 URL Features"| ML["XGBoost Model Artifact"]
    API -->|"4. Optional Live Check"| IW["Isolated Inspection Worker"]
    IW -->|"DNS / SSL / RDAP / HTML Cues"| API
    API -->|"5. Persist Stripped URL & Verdict"| DB
    API -->|"6. Trigger Alert (High / Critical)"| User
    Admin(["Admin"]) -->|"7. Sync Feeds / Review FP / Promote Model"| API
```

---

## 7. Use Case Diagram

```mermaid
flowchart LR
    User(["Normal User"])
    Admin(["Security Admin"])

    User --> UC1["Register / Login / Logout (JWT)"]
    User --> UC2["Scan URL, Batch, QR, or SMS/Email Links"]
    User --> UC3["Run Deep Domain & Passive HTML Check"]
    User --> UC4["Enable Android VPN / iOS Safari / Chrome Auto-Watch"]
    User --> UC5["View History, Alerts, Voice Alerts & Download PDF"]
    User --> UC6["Submit False-Positive Report"]

    Admin --> UC7["Manage Users & Devices"]
    Admin --> UC8["Sync Threat Feeds (URLhaus / PhishTank)"]
    Admin --> UC9["Approve / Reject False Positives"]
    Admin --> UC10["Evaluate, Approve & Rollback ML Models"]
    Admin --> UC11["Inspect Audit Logs & System Statistics"]
```

---

## 8. Entity-Relationship (ER) Diagram

```mermaid
erDiagram
    users ||--o{ devices : owns
    users ||--o{ scan_history : creates
    users ||--o{ alerts : receives
    users ||--o| protection_settings : configures
    users ||--o{ false_positive_reports : submits
    users ||--o{ audit_logs : triggers

    users {
        int id PK
        string email
        string role
        boolean is_active
    }
    scan_history {
        int id PK
        string scan_id UK
        int user_id FK
        string host
        string verdict
        float risk_score
    }
    alerts {
        int id PK
        int user_id FK
        string scan_id
        string severity
        boolean is_read
    }
    threat_database {
        int id PK
        string host UK
        string source
        string status
        int detections
    }
    threat_feed_runs {
        int id PK
        string source
        string status
        int imported_count
    }
    model_versions {
        int id PK
        string version UK
        string artifact_sha256
        boolean is_active
    }
    model_candidates {
        int id PK
        string candidate_id UK
        boolean passed_gate
        string status
    }
```

---

## 9. UML Sequence Diagram (URL Detection & Chrome Auto-Watch)

```mermaid
sequenceDiagram
    participant Chrome as Chrome MV3 Extension
    participant API as FastAPI Backend
    participant Override as Threat DB & Overrides
    participant XGB as XGBoost Predictor
    participant DB as MySQL Database

    Chrome->>Chrome: Local heuristic + synced DNR rule check
    alt Local verdict is phishing
        Chrome->>Chrome: Redirect tab to blocked.html + notify
        Chrome->>API: POST /api/protection/events (chrome_extension)
        API->>DB: Save ScanHistory + Critical/High Alert
    else Local verdict is suspicious or non-internal URL
        Chrome->>API: POST /api/detect (query-stripped URL)
        API->>XGB: Extract 26 features & predict probability
        API->>Override: Apply false-positive & curated feed overrides
        API->>DB: Record ScanHistory, Alert, Aggregates
        API-->>Chrome: Return verdict, risk_score, duplicate info
    end
```

---

## 10. Database Schema
The MySQL schema contains **13 tables** managed via SQLAlchemy and Alembic migrations (head revision `c4a9e71b2d10`):
`alerts`, `audit_logs`, `devices`, `false_positive_reports`, `model_candidates`, `model_versions`, `protection_settings`, `revoked_tokens`, `scan_history`, `scan_statistics`, `threat_database`, `threat_feed_runs`, and `users`.

Full column, index, and foreign-key definitions are auto-generated in [`DATABASE_SCHEMA.md`](DATABASE_SCHEMA.md).

---

## 11. API Summary
All 16 FastAPI router groups under `/api` (plus the internal `inspection_worker` endpoints on port `8001`) are documented in [`API_REFERENCE.md`](API_REFERENCE.md).

---

## 12. Machine Learning Model Evaluation
From [`DATASET_NOTES.md`](DATASET_NOTES.md), [`MODEL_REPORT.md`](MODEL_REPORT.md), and [`model_info.json`](../backend/ml_artifacts/model_info.json):
- **Dataset & Split**: Domain-wise 80/20 `GroupShuffleSplit` (`30,034` training rows; `0` common domains and `0` common URLs between train and test), evaluated across `26` URL-string-only features (zero live network fetching during core inference).
- **Test Metrics (threshold `0.50`)**:
  - Logistic Regression: Accuracy `0.7854`, Precision `0.7992`, Recall `0.7260`, F1 `0.7609`, ROC-AUC `0.8613`, FPR `0.1619`
  - Decision Tree: Accuracy `0.8466`, Precision `0.8547`, Recall `0.8118`, F1 `0.8327`, ROC-AUC `0.8991`, FPR `0.1225`
  - Random Forest: Accuracy `0.8752`, Precision `0.8745`, Recall `0.8577`, F1 `0.8660`, ROC-AUC `0.9383`, FPR `0.1092`
  - **XGBoost (Selected)**: Accuracy `0.8781`, Precision `0.8817`, Recall `0.8555`, F1 `0.8684`, ROC-AUC `0.9455`, FPR `0.1019`
- **Production Operating Threshold (`0.78`)**: Selected on training out-of-fold predictions targeting `FPR <= 5%`, achieving Test Precision `0.9423`, Recall `0.7499`, and FPR `0.0407`.
- **Controlled Update Policy**: Candidate updates (`ml/src/update_pipeline.py` and `/api/admin/model-updates/*`) enforce domain-disjoint validation gates, non-regression checks, explicit admin promotion approval, and instant rollback backups.

---

## 13. Testing Report

All automated suites across backend, ML/security, isolated worker, Chrome extension, Web Dashboard, and Flutter mobile app passed after the final Phase 11 edits:

| Component | Command | Observed Result | Scope / Notes |
|---|---|---|---|
| **Backend API, ML & Security** | `.\venv\Scripts\python.exe -m pytest -q` | **`84 passed, 1 warning` (`112.50s`)** | Runs against isolated test SQLite DB (`test_phishing.db`); covers auth, RBAC, rate limits, SQLi/XSS/SSRF, PDF, threat intel, model updates/rollback, and `0`-overlap dataset leakage check. |
| **Isolated Inspection Worker** | `..\backend\venv\Scripts\python.exe -m pytest -q` | **`17 passed, 1 warning` (`1.41s`)** | Covers SSRF IP/CIDR/port/DNS-rebinding guards, TLS/RDAP helpers, redirect caps, and passive HTML form inspection. |
| **Chrome / Edge Extension** | `node --test browser_extension\tests\extension.test.mjs` | **`5 passed, 0 failed`** | Covers MV3 manifest permissions, URL heuristics, DNR rules, query stripping, localhost bypass, and search-bar URL extraction. |
| **Web Dashboard (`web_dashboard/`)** | `npm run typecheck; npm test; npm run build` | **`0` TS errors, `6 passed` (2 files), built in `6.78s`** | Covers RBAC protection, protection toggle, i18n switching, Email/SMS scanner, and Vite production bundle. |
| **Flutter Mobile App (`mobile_app/`)** | `flutter analyze --no-pub; flutter test --no-pub` | **`No issues found!`, `31` tests (`All tests passed!`)** | Covers onboarding, Android VPN pre-consent/history, iOS Safari screens, QR parsing, verdict cards, and PDF filenames. |
| **Android Kotlin Protection (`android_protection/`)** | `.\gradlew.bat :android_protection:testDebugUnitTest --no-daemon` | **`BUILD SUCCESSFUL` (`29s`, up-to-date)** | Covers IP/UDP packet codec, DNS `NXDOMAIN` replies, and domain classification. |
| **iOS Safari Extension JS (`ios_protection/`)** | `node --test ios_protection\Tests\safari_extension_test.mjs` | **`2 passed, 0 failed`** | Covers Safari hostname extraction and verdict badge formatting (Swift targets require macOS Xcode). |
| **MySQL Schema Migrations** | `.\venv\Scripts\alembic.exe upgrade head` | **At head (`c4a9e71b2d10`, 13 tables)** | Verified live MySQL DDL migration from Phase 5 through Phase 10E (`model_candidates`). |
| **Environment Notes** | — | Docker CLI not installed on build host; iOS Xcode build requires macOS. | Dockerfiles, Compose, Nginx, and Swift targets should be built/verified on target Docker/macOS hosts. |

---

## 14–16. Installation, User & Admin Manuals & Demonstration Guide
Complete setup, Docker/Nginx deployment, backup scripts, User Manual, Admin Manual, and Demonstration Guide are documented in [`DEPLOYMENT_AND_USER_MANUAL.md`](DEPLOYMENT_AND_USER_MANUAL.md).

---

## 17. Future Enhancements
1. Automated headless browser screenshot capture inside an ephemeral container sandbox (`ENABLE_SANDBOX_SCREENSHOT=true`) with perceptual phishing-brand visual similarity comparison.
2. Push notification delivery via Firebase Cloud Messaging (FCM) worker for real-time cross-device emergency alerts when a high-risk threat is blocked on another device.
3. Scheduled background threat-feed synchronization cron/Celery worker and automated weekly digest PDF exports.
4. App Store / Play Store production signing, macOS Xcode build pipeline for `ios_protection`, and Chrome Web Store packaging for `browser_extension`.
