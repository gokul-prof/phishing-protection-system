# PhishGuard AI Web Dashboard & Admin Panel (Phase 9)

React + TypeScript web console connected to the FastAPI backend for account protection management, threat analytics, downloadable PDF reports, and role-based administration.

## Features

### User Dashboard (`role = user` or `admin`)
- **Protection Overview & Account Security Score**: Sync `enabled`, `block_phishing`, and `notify_suspicious` preferences with transparent posture breakdown (`0-100`).
- **URL & Batch Scanner**: Check single URLs or up to 20 URLs at once via `POST /api/detect` and `/api/detect/batch`.
- **Scan History**: Search by host/URL, filter by verdict (`legitimate`, `suspicious`, `phishing`), paginate, report false positives, delete scans, and download PDF reports (`GET /api/reports/pdf/{scan_id}`).
- **Security Alerts**: Filter unread warnings and mark alerts read.
- **Devices & Reports**: Register/remove protected `web`, `android`, `ios`, or `extension` devices and access recent PDF security reports.
- **Settings**: Dark/light theme toggle and English / Tamil (`தமிழ்`) / Tanglish UI switcher.

### Admin Panel (`role = admin` only)
- **Admin Overview**: Total users, active accounts, registered devices, phishing vs legitimate detections, 24h scans, global 14-day verdict chart, and recent threat records.
- **User Management**: Email search, pagination, account enable/disable, and role promotion/demotion (self-lockout protected).
- **Threat Database Management**: Search/filter malicious hosts (`active`, `false_positive`, `expired`), add new hosts, and update status.
- **Datasets & EDA**: Cleaned/split CSV row counts, source counts, 26 URL features, 5-fold CV & test benchmark comparison charts, and authenticated Phase 2/3 PNG charts.
- **Model Versions**: Model metrics, threshold policy, serving SHA-256 verification, and controlled registration of the serving model artifact.
- **False-Positive Review**: Approve or reject user false-positive disputes (`pending`, `approved`, `rejected`).
- **Audit Logs**: Searchable, action-filtered pagination over `audit_logs`.

## Windows Setup & Running

### 1. Start FastAPI Backend (Terminal 1)
```powershell
cd "c:\Users\ADMIN\Downloads\phishing-protection-system-phase1 - Copy\phishing-protection-system\backend"
.\venv\Scripts\activate
uvicorn app.main:app --reload --port 8000
```

### 2. Optional: Promote a User to Admin
Register an account through Swagger UI or the Web Dashboard `/register` page, then run:
```powershell
cd "c:\Users\ADMIN\Downloads\phishing-protection-system-phase1 - Copy\phishing-protection-system\backend"
.\venv\Scripts\python.exe scripts\make_admin.py you@example.com
```

### 3. Run React Web Dashboard (Terminal 2)
```powershell
cd "c:\Users\ADMIN\Downloads\phishing-protection-system-phase1 - Copy\phishing-protection-system\web_dashboard"
npm install
npm run dev
```
Open `http://localhost:5173`. Vite proxies `/api` requests automatically to `http://127.0.0.1:8000`.

## Verification Commands
```powershell
cd "c:\Users\ADMIN\Downloads\phishing-protection-system-phase1 - Copy\phishing-protection-system\web_dashboard"
npm run typecheck
npm test
npm run build
```
