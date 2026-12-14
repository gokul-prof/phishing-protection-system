# Phase 10 — Advanced Security Features (Steps 10A–10E)

## Step 10A: URL & Domain Analysis + Isolated Worker (`inspection_worker/`)
- Active DNS, TLS/SSL certificate, RDAP domain age, and redirect-chain checks run inside the standalone `inspection_worker` service (`port 8001`), never inside the main FastAPI server.
- Enforces strict `http`/`https` schemes, allowed ports `{80, 443, 8080, 8443}`, non-public IP blocking (`127.0.0.0/8`, `10/8`, `172.16/12`, `192.168/16`, `169.254.169.254`, `100.64/10`, `::1`, `fe80::/10`), `.local`/`.internal` blocking, and resolved-IP socket pinning to mitigate DNS rebinding.
- Backend endpoint: `POST /api/analyze/domain`.

## Step 10B: Passive Website Analysis
- Isolated worker endpoint `POST /inspect` and backend endpoint `POST /api/analyze/deep`.
- Fetches HTML passively via IP-pinned HTTP/HTTPS (`max 3` SSRF-validated redirects, `256 KB` cap, zero JavaScript execution).
- Detects password login fields, cross-domain or plain-HTTP form actions, hidden iframes, meta-refresh / JS redirect cues, and brand mismatch lures, producing multilingual safety explanations.

## Step 10C: Additional Features
- Duplicate URL detection (`is_duplicate`, `previous_scan_id`) on `/api/detect` and `/api/analyze/*`.
- Emergency alerts (`severity = "critical"`) for high-confidence phishing or curated threat-feed matches.
- Email/SMS link checking via `POST /api/analyze/message` (`web_dashboard` `/inspector` + Flutter SMS/Email checker sheet).
- Chrome/Edge Manifest V3 Browser Extension in `browser_extension/` (`declarativeNetRequest` blocking, `webNavigation`, Shadow DOM form warning).
- Voice alerts via Web Speech API (`web_dashboard`) and native Android `TextToSpeech` (`mobile_app`).

## Step 10D: Real-Time Threat Intelligence
- `POST /api/admin/threat-intel/sync` and `GET /api/admin/threat-intel/runs` (`threat_feed_runs` table).
- Supports URLhaus (`urlhaus.abuse.ch`), PhishTank (`PHISHTANK_FEED_URL`, subject to current API registration/terms), and curated bulk feeds with host validation, Tranco allowlist protection, deduplication, source attribution, and false-positive preservation.

## Step 10E: Controlled Automatic Model Updates
- `ml/src/update_pipeline.py` and `backend/app/services/model_update_service.py` (`model_candidates` table).
- Validates dataset CSV columns, nulls, binary classes, and domain groups; evaluates candidate vs incumbent production model on domain-disjoint `GroupShuffleSplit`.
- Requires validation gate pass + explicit admin approval (`POST /api/admin/model-updates/{candidate_id}/promote`), automatically backing up the incumbent model and supporting rollback (`POST /api/admin/model-versions/{version}/rollback`).
