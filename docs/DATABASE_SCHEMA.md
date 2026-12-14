# Database Schema

Generated from the SQLAlchemy models by `backend/scripts/export_schema_doc.py`.
Do not edit by hand. Re-run the script after a model change.

## alerts

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| user_id | INTEGER | no | FK -> users.id, index |
| scan_id | VARCHAR(32) | no | index |
| severity | VARCHAR(10) | no |  |
| title | VARCHAR(100) | no |  |
| message | VARCHAR(300) | no |  |
| is_read | BOOLEAN | no | index |
| created_at | DATETIME | no | index |

## audit_logs

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| user_id | INTEGER | yes | FK -> users.id |
| action | VARCHAR(50) | no | index |
| target | VARCHAR(255) | yes |  |
| ip_address | VARCHAR(45) | yes |  |
| detail | VARCHAR(500) | yes |  |
| created_at | DATETIME | no | index |

- Composite index `ix_audit_user_created`: (user_id, created_at)

## devices

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| device_id | VARCHAR(32) | no | unique, index |
| user_id | INTEGER | no | FK -> users.id, index |
| name | VARCHAR(100) | no |  |
| platform | VARCHAR(20) | no |  |
| app_version | VARCHAR(20) | yes |  |
| push_token | VARCHAR(512) | yes |  |
| registered_at | DATETIME | no |  |
| last_seen_at | DATETIME | no |  |

## false_positive_reports

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| report_id | VARCHAR(32) | no | unique, index |
| user_id | INTEGER | no | FK -> users.id, index |
| scan_id | VARCHAR(32) | no | index |
| host | VARCHAR(255) | no | index |
| comment | VARCHAR(500) | yes |  |
| status | VARCHAR(20) | no | index |
| reviewed_by | INTEGER | yes | FK -> users.id |
| reviewed_at | DATETIME | yes |  |
| created_at | DATETIME | no | index |

## model_candidates

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| candidate_id | VARCHAR(40) | no | unique, index |
| model_name | VARCHAR(50) | no |  |
| dataset_source | VARCHAR(255) | no |  |
| dataset_sha256 | VARCHAR(64) | no |  |
| train_rows | INTEGER | no |  |
| test_rows | INTEGER | no |  |
| threshold | FLOAT | no |  |
| candidate_metrics_json | TEXT | no |  |
| prod_metrics_json | TEXT | no |  |
| passed_gate | BOOLEAN | no | index |
| gate_reason | VARCHAR(255) | no |  |
| status | VARCHAR(20) | no | index |
| artifact_dir | VARCHAR(255) | no |  |
| created_by | INTEGER | yes |  |
| promoted_by | INTEGER | yes |  |
| promoted_at | DATETIME | yes |  |
| created_at | DATETIME | no | index |

## model_versions

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| version | VARCHAR(30) | no | unique, index |
| model_name | VARCHAR(50) | no |  |
| threshold | FLOAT | no |  |
| train_rows | INTEGER | yes |  |
| metrics_json | TEXT | yes |  |
| artifact_sha256 | VARCHAR(64) | yes |  |
| is_active | BOOLEAN | no | index |
| notes | VARCHAR(255) | yes |  |
| created_at | DATETIME | no |  |

## protection_settings

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| user_id | INTEGER | no | FK -> users.id, unique, index |
| enabled | BOOLEAN | no |  |
| block_phishing | BOOLEAN | no |  |
| notify_suspicious | BOOLEAN | no |  |
| updated_at | DATETIME | no |  |

## revoked_tokens

| Column | Type | Null | Key / Index |
|---|---|---|---|
| jti | VARCHAR(64) | no | PK |
| expires_at | DATETIME | no |  |

## scan_history

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| scan_id | VARCHAR(32) | no | unique, index |
| user_id | INTEGER | no | FK -> users.id, index |
| url | VARCHAR(2048) | no |  |
| host | VARCHAR(255) | no | index |
| verdict | VARCHAR(20) | no | index |
| risk_score | FLOAT | yes |  |
| reason | VARCHAR(100) | no |  |
| model_name | VARCHAR(50) | no |  |
| created_at | DATETIME | no | index |

## scan_statistics

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| stat_date | DATE | no | index |
| verdict | VARCHAR(20) | no |  |
| count | INTEGER | no |  |

- Unique constraint `uq_stat_date_verdict`: (stat_date, verdict)

## threat_database

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| host | VARCHAR(255) | no | unique, index |
| source | VARCHAR(30) | no | index |
| confidence | FLOAT | yes |  |
| status | VARCHAR(20) | no | index |
| detections | INTEGER | no |  |
| first_seen_at | DATETIME | no |  |
| last_seen_at | DATETIME | no |  |

## threat_feed_runs

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| source | VARCHAR(30) | no | index |
| status | VARCHAR(20) | no | index |
| fetched_count | INTEGER | no |  |
| added_count | INTEGER | no |  |
| updated_count | INTEGER | no |  |
| skipped_count | INTEGER | no |  |
| error_message | TEXT | yes |  |
| started_at | DATETIME | no | index |
| finished_at | DATETIME | yes |  |

## users

| Column | Type | Null | Key / Index |
|---|---|---|---|
| id | INTEGER | no | PK |
| email | VARCHAR(255) | no | unique, index |
| full_name | VARCHAR(100) | no |  |
| password_hash | VARCHAR(255) | no |  |
| role | VARCHAR(20) | no |  |
| is_active | BOOLEAN | no |  |
| created_at | DATETIME | no |  |
