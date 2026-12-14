# REST API Documentation — PhishGuard AI

Base URL (Local): `http://127.0.0.1:8000/api`  
Interactive OpenAPI / Swagger UI: `http://127.0.0.1:8000/docs`  
Isolated Inspection Worker Base URL (Internal only): `http://127.0.0.1:8001`

---

## 1. Health
| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `GET` | `/api/health` | Public | Returns `{ "status": "success", "message": "Phishing Protection API is running", "version": "1.0.0" }`. |

## 2. Authentication (`/api/auth`)
| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `POST` | `/api/auth/register` | Public (5/min) | Create user account (`email`, `full_name`, `password`). |
| `POST` | `/api/auth/login` | Public (10/min) | OAuth2 password form (`username` = email, `password`) -> Bearer JWT token. |
| `POST` | `/api/auth/logout` | Bearer | Revokes active JWT (`revoked_tokens` table). |
| `GET` | `/api/auth/profile` | Bearer | Returns authenticated user profile. |

## 3. URL & Batch Detection (`/api/detect`)
| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `POST` | `/api/detect` | Optional Bearer (60/min) | Predicts `legitimate`, `suspicious`, or `phishing`, checks overrides/threat feeds, detects duplicates, and stores scan + alerts if authenticated. |
| `POST` | `/api/detect/batch` | Bearer (10/min) | Scans a list of URLs in one request. |
| `GET` | `/api/detect/{scan_id}` | Bearer | Retrieves a single scan belonging to the current user. |

## 4. Advanced Domain, Passive Website & Message Analysis (`/api/analyze`)
| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `POST` | `/api/analyze/domain` | Optional Bearer (20/min) | Runs URL features, reputation/blocklist check, and delegates live DNS/SSL/RDAP/redirect inspection to the isolated `inspection_worker`. |
| `POST` | `/api/analyze/deep` | Optional Bearer (20/min) | Performs domain analysis plus isolated passive HTML parsing (`max 3` redirects, `256 KB` cap, zero JS execution). |
| `POST` | `/api/analyze/message` | Optional Bearer (30/min) | Extracts and scans links inside user-submitted Email, SMS, or Chat text. |

## 5. History, Alerts, Statistics & PDF Reports
| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `GET` | `/api/history` | Bearer | Paginated user scan history (`page`, `page_size`, `verdict`, `q` search). |
| `GET` | `/api/history/{scan_id}` | Bearer | Get single scan detail. |
| `DELETE` | `/api/history/{scan_id}` | Bearer | Delete a scan record (`204`). |
| `GET` | `/api/alerts` | Bearer | Paginated security alerts (`unread_only` filter supported). |
| `PATCH` | `/api/alerts/{alert_id}/read` | Bearer | Marks an alert as read. |
| `GET` | `/api/stats/me` | Bearer | User dashboard totals (`total_scans`, `scans_by_verdict`, `scans_last_7_days`, `unread_alerts`). |
| `GET` | `/api/stats/me/daily` | Bearer | Daily scan trend (`days` query parameter). |
| `GET` | `/api/reports/pdf/{scan_id}` | Bearer (20/min) | Generates downloadable ReportLab PDF security report. |

## 6. Protection, Threat Sync & Devices
| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `GET` | `/api/protection/status` | Bearer | Current protection flags and device count. |
| `POST` | `/api/protection/enable` | Bearer | Enables protection state. |
| `POST` | `/api/protection/disable` | Bearer | Disables protection state. |
| `PATCH` | `/api/protection/preferences` | Bearer | Updates `block_phishing` and `notify_suspicious`. |
| `GET` | `/api/protection/threats` | Bearer (30/min) | Returns active `blocked_hosts` and `allowlisted_hosts` for Android VPN, iOS Safari, and Chrome extension sync. |
| `POST` | `/api/protection/events` | Bearer (30/min) | Uploads background blocked/warned domain events (`source`: `android_vpn`, `ios_safari`, or `chrome_extension`) with 60s deduplication. |
| `POST` | `/api/devices/register` | Bearer | Registers device (`platform`: `android`, `ios`, `web`, or `extension`; max 10 per user). |
| `GET` | `/api/devices` | Bearer | Lists registered devices (never returns `push_token`). |
| `DELETE` | `/api/devices/{device_id}` | Bearer | Unregisters a device (`204`). |
| `POST` | `/api/false-positives` | Bearer (10/min) | Reports a suspicious/phishing scan as safe for admin review. |
| `GET` | `/api/false-positives` | Bearer | Lists current user's false-positive reports. |

## 7. Admin Endpoints (`/api/admin`, Requires `role == "admin"`)
| Method | Endpoint | Description |
|---|---|---|
| `GET` | `/api/admin/users` | Paginated user listing. |
| `PATCH` | `/api/admin/users/{user_id}` | Update user active state or role. |
| `GET` | `/api/admin/threats` | Paginated `threat_database` management. |
| `POST` | `/api/admin/threats` | Manually add threat entry (`201`). |
| `PATCH` | `/api/admin/threats/{host}` | Update threat status (`active`, `false_positive`, etc.). |
| `GET` | `/api/admin/statistics` | System-wide detection, alert, user, and device metrics. |
| `GET` | `/api/admin/statistics/daily` | System-wide daily counts. |
| `GET` | `/api/admin/datasets` | Dataset files, benchmark metrics, and chart metadata. |
| `GET` | `/api/admin/datasets/charts/{category}/{filename}` | Serves generated EDA/model evaluation PNG charts. |
| `GET` | `/api/admin/audit-logs` | Paginated audit trail (`action`, `q` filters). |
| `GET` | `/api/admin/false-positives` | Lists submitted false-positive reports. |
| `PATCH` | `/api/admin/false-positives/{report_id}` | Approves or rejects false-positive reports. |
| `POST` | `/api/admin/threat-intel/sync` | Syncs URLhaus, PhishTank, or custom threat lists (`threat_feed_runs`). |
| `GET` | `/api/admin/threat-intel/runs` | Lists threat feed sync run history. |
| `GET` | `/api/admin/model-versions` | Lists registered production & archived models with SHA-256 checksums. |
| `POST` | `/api/admin/model-versions/register-current` | Registers currently serving model artifact. |
| `POST` | `/api/admin/model-versions/{version}/rollback` | Restores a backed-up model version and hot-reloads prediction service. |
| `POST` | `/api/admin/model-updates/evaluate` | Validates CSV/rows, trains candidate on domain-disjoint split, evaluates release gate. |
| `GET` | `/api/admin/model-updates/candidates` | Lists evaluated model candidates. |
| `POST` | `/api/admin/model-updates/{candidate_id}/promote` | Promotes an approved candidate after backing up incumbent production artifacts. |

## 8. Isolated Worker Endpoints (`inspection_worker`, Internal Port `8001`)
| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `GET` | `/health` | Public | Returns worker health & `sandbox_screenshot_enabled` flag. |
| `POST` | `/inspect-domain` | `X-Inspector-Token` | SSRF-hardened DNS, TLS certificate, RDAP age, and redirect chain check. |
| `POST` | `/inspect` | `X-Inspector-Token` | Domain checks plus passive HTML analysis (`262,144` byte cap, zero script execution). |
