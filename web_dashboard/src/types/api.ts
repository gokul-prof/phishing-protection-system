export type Verdict = "legitimate" | "suspicious" | "phishing";
export type Role = "user" | "admin";
export type Platform = "android" | "ios" | "web" | "extension";
export type ThreatStatus = "active" | "false_positive" | "expired";
export type ThreatSource = "admin" | "phishtank" | "urlhaus" | "model_detection";
export type FalsePositiveStatus = "pending" | "approved" | "rejected";

export interface User {
  id: number;
  email: string;
  full_name: string;
  role: Role;
  created_at: string;
}

export interface TokenResponse {
  access_token: string;
  token_type: string;
  expires_in: number;
}

export interface DetectResponse {
  url: string;
  host: string;
  verdict: Verdict;
  risk_score: number | null;
  reason: string;
  model_name: string;
  disclaimer: string;
  scan_id: string | null;
  is_duplicate?: boolean;
  previous_scan_id?: string | null;
  previous_scanned_at?: string | null;
}

export interface DeepAnalyzeResponse {
  url: string;
  host: string;
  verdict: Verdict;
  risk_score: number | null;
  reason: string;
  model_name: string;
  disclaimer: string;
  scan_id: string | null;
  is_duplicate: boolean;
  previous_scan_id: string | null;
  previous_scanned_at: string | null;
  emergency_alert: boolean;
  https_submitted: boolean;
  url_signals: Record<string, unknown>;
  reputation: Record<string, unknown>;
  blocklist_match: Record<string, unknown>;
  live_inspection_status: string;
  dns: Record<string, unknown> | null;
  ssl: Record<string, unknown> | null;
  domain_age: Record<string, unknown> | null;
  redirects: Record<string, unknown> | null;
  page_analysis: Record<string, unknown> | null;
  risk_factors: string[];
  safety_explanation: string;
  multilingual_summary: Record<string, string>;
  voice_alert_text: string | null;
}

export interface ExtractedLinkVerdict {
  url: string;
  host: string | null;
  verdict: Verdict | null;
  risk_score: number | null;
  reason: string;
  scan_id: string | null;
  is_duplicate: boolean;
  error: string | null;
}

export interface MessageAnalyzeResponse {
  channel: "email" | "sms" | "chat";
  extracted_urls_count: number;
  overall_verdict: Verdict;
  emergency_alert: boolean;
  social_engineering_cues: string[];
  links: ExtractedLinkVerdict[];
  safety_explanation: string;
  multilingual_summary: Record<string, string>;
  voice_alert_text: string | null;
}

export interface ThreatFeedRunItem {
  id: number;
  source: string;
  status: string;
  fetched_count: number;
  added_count: number;
  updated_count: number;
  skipped_count: number;
  error_message: string | null;
  started_at: string;
  finished_at: string | null;
}

export interface ModelCandidateItem {
  candidate_id: string;
  model_name: string;
  dataset_source: string;
  dataset_sha256: string;
  train_rows: number;
  test_rows: number;
  threshold: number;
  candidate_metrics: Record<string, number>;
  prod_metrics: Record<string, number>;
  passed_gate: boolean;
  gate_reason: string;
  status: string;
  promoted_at: string | null;
  created_at: string;
}

export interface BatchItem {
  url: string;
  result: DetectResponse | null;
  error: string | null;
}

export interface BatchResponse {
  results: BatchItem[];
}

export interface ScanItem {
  scan_id: string;
  url: string;
  host: string;
  verdict: Verdict;
  risk_score: number | null;
  reason: string;
  model_name: string;
  created_at: string;
}

export interface PageResult<T> {
  items: T[];
  total: number;
  page: number;
  page_size: number;
}

export interface AlertItem {
  id: number;
  scan_id: string;
  severity: string;
  title: string;
  message: string;
  is_read: boolean;
  created_at: string;
}

export interface ProtectionStatus {
  enabled: boolean;
  block_phishing: boolean;
  notify_suspicious: boolean;
  updated_at: string | null;
  device_count: number;
  note: string;
}

export interface DeviceItem {
  device_id: string;
  name: string;
  platform: Platform;
  app_version: string | null;
  registered_at: string;
  last_seen_at: string;
}

export interface MyStats {
  total_scans: number;
  scans_by_verdict: Record<Verdict, number>;
  scans_last_7_days: number;
  unread_alerts: number;
}

export interface DailyStat {
  stat_date: string;
  legitimate: number;
  suspicious: number;
  phishing: number;
}

export interface FalsePositiveItem {
  report_id: string;
  scan_id: string;
  host: string;
  comment: string | null;
  status: FalsePositiveStatus;
  created_at: string;
  reviewed_at: string | null;
}

export interface AdminUserItem {
  id: number;
  email: string;
  full_name: string;
  role: Role;
  is_active: boolean;
  created_at: string;
}

export interface ThreatItem {
  host: string;
  source: string;
  status: ThreatStatus;
  detections: number;
  confidence: number | null;
  first_seen_at: string;
  last_seen_at: string;
}

export interface AdminStatistics {
  total_users: number;
  active_users: number;
  total_devices: number;
  total_scans: number;
  scans_by_verdict: Record<Verdict, number>;
  scans_last_24h: number;
  total_alerts: number;
  unread_alerts: number;
}

export interface AuditLogItem {
  id: number;
  user_id: number | null;
  action: string;
  target: string | null;
  ip_address: string | null;
  detail: string | null;
  created_at: string;
}

export interface ModelVersionItem {
  version: string;
  model_name: string;
  threshold: number;
  train_rows: number | null;
  test_metrics: Record<string, number>;
  artifact_sha256: string | null;
  is_active: boolean;
  is_serving: boolean;
  notes: string | null;
  created_at: string | null;
}

export interface AdminFalsePositiveItem extends FalsePositiveItem {
  user_id: number;
  reviewed_by: number | null;
}

export interface DatasetFileInfo {
  name: string;
  stage: string;
  size_bytes: number;
  rows: number | null;
  legitimate_rows: number | null;
  phishing_rows: number | null;
}

export interface ModelBenchmarkRow {
  model: string;
  accuracy: number;
  precision: number;
  recall: number;
  f1: number;
  roc_auc: number;
  fpr: number;
}

export interface ChartInfo {
  category: "eda" | "model";
  filename: string;
  title: string;
}

export interface DatasetOverview {
  available: boolean;
  files: DatasetFileInfo[];
  sources: Record<string, number>;
  path_balance: Record<string, number>;
  feature_count: number;
  cv_benchmarks: ModelBenchmarkRow[];
  test_benchmarks: ModelBenchmarkRow[];
  charts: ChartInfo[];
  notes_markdown: string | null;
}
