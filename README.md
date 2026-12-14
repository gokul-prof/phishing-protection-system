# AI-Based Phishing Website Detection & Automatic Protection System

Cross-platform cybersecurity platform combining URL-string Machine Learning (XGBoost), real-time threat intelligence feeds (URLhaus / PhishTank / curated blocklists), isolated domain & passive HTML analysis, FastAPI + MySQL backend, Flutter Android/iOS mobile apps, native Android DNS-only VPN & iOS Safari Web Extensions, Chrome/Edge MV3 Browser Extension, and React/TypeScript Web Dashboard & Admin Panel.

## Project Structure
- `backend/` — FastAPI modular API, SQLAlchemy models, Alembic migrations, ML predictor, ReportLab PDF reports
- `inspection_worker/` — Isolated SSRF-hardened worker service (`port 8001`) for DNS, TLS, RDAP, redirects, and passive HTML parsing
- `ml/` — Dataset curation, 26 URL features, training/evaluation scripts, EDA & model evaluation figures
- `mobile_app/` — Flutter Android/iOS mobile app (English, Tamil, Tanglish, QR scanner, voice alerts, PDF download)
- `android_protection/` — Kotlin DNS-only `VpnService` (`10.120.0.2/32`, no HTTPS interception / no MITM)
- `ios_protection/` — Swift Safari Web Extension, Content Blocker (`blockerList.json`), and App Group bridge
- `web_dashboard/` — React + TypeScript user dashboard & admin control panel
- `browser_extension/` — Chrome / Edge Manifest V3 automatic browsing & search protection extension
- `deployment/` — Docker Compose, Nginx reverse proxy & TLS examples, MySQL backup scripts
- `docs/` — Architecture, ER/UML/DFD diagrams, schema, ML evaluation, API reference, deployment & final project report

## Quick Start (Local Development)
See [`docs/DEPLOYMENT_AND_USER_MANUAL.md`](docs/DEPLOYMENT_AND_USER_MANUAL.md) for step-by-step Windows PowerShell run instructions, or [`deployment/docker-compose.yml`](deployment/docker-compose.yml) for containerized deployment.

- Backend API Health: `http://127.0.0.1:8000/api/health`
- Swagger UI: `http://127.0.0.1:8000/docs`
- Web Dashboard: `http://localhost:5173`

## Documentation Index
- [`docs/FINAL_PROJECT_REPORT.md`](docs/FINAL_PROJECT_REPORT.md) — Complete Phase 11 Report (Abstract, Architecture, DFD, Use Case, ER, UML, Testing, Future Scope)
- [`docs/API_REFERENCE.md`](docs/API_REFERENCE.md) — REST API Reference
- [`docs/DEPLOYMENT_AND_USER_MANUAL.md`](docs/DEPLOYMENT_AND_USER_MANUAL.md) — Installation, Docker/Nginx, User & Admin Manuals, Demo Guide
- [`docs/DATABASE_SCHEMA.md`](docs/DATABASE_SCHEMA.md) — Auto-generated 13-table database schema
- [`docs/MODEL_REPORT.md`](docs/MODEL_REPORT.md) & [`docs/DATASET_NOTES.md`](docs/DATASET_NOTES.md) — ML evaluation & dataset documentation
- [`docs/PHASE10_SECURITY_FEATURES.md`](docs/PHASE10_SECURITY_FEATURES.md) — Isolated analysis, MV3 extension, threat intel & controlled ML updates
- [`docs/ANDROID_PROTECTION_GUIDE.md`](docs/ANDROID_PROTECTION_GUIDE.md) & [`docs/IOS_PROTECTION_GUIDE.md`](docs/IOS_PROTECTION_GUIDE.md) — Mobile platform protection guides
