# Installation, Deployment, User & Admin Manual

## 1. Local Development Installation Guide (Windows PowerShell)

### Prerequisites
- Python `3.12` (venv at `backend/venv`)
- MySQL `8.x` running on `localhost:3306`
- Node.js `20+` & npm
- Flutter SDK & Android Studio (`adb` in `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe`)

### Setup & Migrations
```powershell
cd "C:\Users\ADMIN\Downloads\phishing-protection-system-phase1 - Copy\phishing-protection-system\backend"
.\venv\Scripts\alembic.exe upgrade head
.\venv\Scripts\python.exe scripts\register_model.py
```

Ensure `backend/.env` sets strong values (minimum 32-char `SECRET_KEY`, MySQL `DATABASE_URL`, and `INSPECTOR_SERVICE_URL=http://127.0.0.1:8001`). Never commit `.env`.

### Running Services Locally
1. **Isolated Inspection Worker (`port 8001`)**:
   ```powershell
   cd "C:\Users\ADMIN\Downloads\phishing-protection-system-phase1 - Copy\phishing-protection-system\inspection_worker"
   ..\backend\venv\Scripts\uvicorn.exe app.main:app --host 127.0.0.1 --port 8001
   ```
2. **FastAPI Backend (`port 8000`)**:
   ```powershell
   cd "C:\Users\ADMIN\Downloads\phishing-protection-system-phase1 - Copy\phishing-protection-system\backend"
   .\venv\Scripts\uvicorn.exe app.main:app --reload --host 0.0.0.0 --port 8000
   ```
3. **React Web Dashboard (`port 5173`)**:
   ```powershell
   cd "C:\Users\ADMIN\Downloads\phishing-protection-system-phase1 - Copy\phishing-protection-system\web_dashboard"
   npm run dev
   ```
4. **Flutter Mobile App (Android USB)**:
   ```powershell
   cd "C:\Users\ADMIN\Downloads\phishing-protection-system-phase1 - Copy\phishing-protection-system\mobile_app"
   & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" reverse tcp:8000 tcp:8000
   flutter run
   ```

---

## 2. Production Docker & Nginx Deployment Guide

All container definitions live in `backend/Dockerfile`, `inspection_worker/Dockerfile`, `web_dashboard/Dockerfile`, and `deployment/`:

1. Install Docker Desktop (Windows) or Docker Engine + Compose plugin (Linux).
2. Configure secrets:
   ```powershell
   cd "C:\Users\ADMIN\Downloads\phishing-protection-system-phase1 - Copy\phishing-protection-system\deployment"
   Copy-Item .env.docker.example .env
   ```
   Edit `deployment/.env` with strong random values for `MYSQL_ROOT_PASSWORD`, `MYSQL_PASSWORD`, `SECRET_KEY` (32+ chars), and `INSPECTOR_TOKEN`.
3. Launch all services (`mysql`, isolated `inspection_worker`, `backend`, Nginx `web_dashboard`):
   ```powershell
   docker compose --env-file .env up -d --build
   ```
4. **HTTPS Configuration**:
   - Use [`deployment/nginx/ssl-https.conf.example`](ssl-https.conf.example) with Let's Encrypt / Certbot certificates (`TLSv1.2` / `TLSv1.3`, HSTS enabled).
5. **Backups & Monitoring**:
   - Windows backup: [`deployment/scripts/backup_mysql.ps1`](../deployment/scripts/backup_mysql.ps1) (reads `$env:MYSQL_PASSWORD`).
   - Linux cron backup: [`deployment/scripts/backup_mysql.sh`](../deployment/scripts/backup_mysql.sh).
   - Container healthchecks monitor `/api/health`, `/health` (worker), and `mysqladmin ping`; FastAPI logs structured `X-Request-ID` timings without query strings.

---

## 3. User Manual

1. **Web Dashboard (`http://localhost:5173`)**:
   - **Register / Login**: Create an account on `/register` or sign in on `/login`.
   - **Overview (`/`)**: Inspect safety score, total scans, verdict breakdown, and protection toggle.
   - **URL Scanner (`/scan`)**: Scan any URL; repeated submissions show a **Duplicate URL** badge referencing the earlier scan.
   - **Deep & Email/SMS (`/inspector`)**: Run live DNS/SSL/RDAP/HTML inspection on a URL, or paste SMS/Email/Chat text to extract and scan embedded links.
   - **History (`/history`) & Alerts (`/alerts`)**: Search history, download PDF reports, flag false positives, and review critical **EMERGENCY** alerts.
   - **Settings (`/settings`)**: Switch theme (Light/Dark), language (English / Tamil / Tanglish), and Voice Alerts.
2. **Chrome / Edge Extension (`browser_extension/`)**:
   - Load unpacked from `chrome://extensions` (Developer mode ON).
   - Sign in via **Connect Account** in the toolbar popup.
   - Keep **Auto-watch Chrome browsing -> App** enabled: visited sites, Chrome Search URL/domain queries, blocked phishing links, and insecure login forms sync automatically into Web Dashboard & Mobile App History/Alerts.
3. **Flutter Mobile App (`mobile_app/`)**:
   - **Scan & QR**: Paste links, scan QR codes, or use **Scan SMS / Email Message** (`TextToSpeech` spoken alerts on Android).
   - **Android Protection**: Enable user-consented DNS-only `VPNService` for domain-level blocking/warnings without HTTPS interception (see [`ANDROID_PROTECTION_GUIDE.md`](ANDROID_PROTECTION_GUIDE.md)).
   - **iOS Protection**: Enable Safari Web Extension + Content Blocker rules per [`IOS_PROTECTION_GUIDE.md`](IOS_PROTECTION_GUIDE.md).

---

## 4. Admin Manual

Promote an account via `backend/scripts/make_admin.py` (or admin panel) to access `/admin`:
1. **Admin Overview (`/admin`)**: View total users, active devices, detection totals, and daily trends.
2. **Users (`/admin/users`)**: Activate/deactivate users or manage roles.
3. **Threats & Threat Intel (`/admin/threats`)**: Add/override threat hosts and run **Threat Feed Sync** (`URLhaus`, `PhishTank` when configured with registered URL, or bulk lists) with run audit logs.
4. **False Positives (`/admin/false-positives`)**: Approve/reject user false-positive reports (approved `false_positive` entries override threat feeds).
5. **Datasets (`/admin/datasets`)**: Inspect feature counts, dataset splits, and EDA/evaluation charts.
6. **Model Versions & Updates (`/admin/models`)**: Evaluate candidate models (`cleaned/urls_clean.csv`) via domain-disjoint validation gates, explicitly click **Approve & Promote** (automatic pre-promotion backup), or click **Rollback** to restore a prior snapshot.
7. **Audit Logs (`/admin/audit-logs`)**: Review security-sensitive admin and authentication actions.

---

## 5. Demonstration Guide (Quick Walkthrough)

1. Verify `GET http://127.0.0.1:8000/api/health` returns `200 OK` (`"status": "success"`).
2. Log in on Web Dashboard (`http://localhost:5173`), enable protection, and open **Deep & Email/SMS** (`/inspector`) to scan `https://www.wikipedia.org` and an SMS lure containing `http://hdfc-kyc-verify-update-login.invalid/signin`.
3. Download the PDF security report from **History**.
4. Load & connect the Chrome Extension, search `http://phishing-test.invalid` in Chrome, and observe the in-page Search Alert banner + synced entry in **History** and **Alerts**.
5. Log in as Admin, run a threat-feed check or candidate model gate evaluation on `/admin/models`, and demonstrate rollback safety.
