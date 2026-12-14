import type {
  AdminFalsePositiveItem,
  AdminStatistics,
  AdminUserItem,
  AlertItem,
  AuditLogItem,
  BatchResponse,
  DailyStat,
  DatasetOverview,
  DeepAnalyzeResponse,
  DetectResponse,
  DeviceItem,
  FalsePositiveItem,
  FalsePositiveStatus,
  MessageAnalyzeResponse,
  ModelCandidateItem,
  ModelVersionItem,
  MyStats,
  PageResult,
  Platform,
  ProtectionStatus,
  Role,
  ScanItem,
  ThreatFeedRunItem,
  ThreatItem,
  ThreatSource,
  ThreatStatus,
  TokenResponse,
  User,
  Verdict,
} from "../types/api";

const API_BASE = (import.meta.env.VITE_API_BASE_URL as string | undefined)?.replace(/\/+$/, "") || "/api";

export class ApiError extends Error {
  status: number;
  detail: string;

  constructor(status: number, detail: string) {
    super(detail);
    this.status = status;
    this.detail = detail;
  }
}

type UnauthorizedHandler = () => void;

let tokenGetter: () => string | null = () => null;
let unauthorizedHandler: UnauthorizedHandler | null = null;

export function configureApiClient(
  getToken: () => string | null,
  onUnauthorized: UnauthorizedHandler
): void {
  tokenGetter = getToken;
  unauthorizedHandler = onUnauthorized;
}

function buildUrl(path: string, params?: Record<string, string | number | boolean | undefined | null>): string {
  const normalized = path.startsWith("/") ? path : `/${path}`;
  const full = `${API_BASE}${normalized}`;
  if (!params) return full;

  const qs = new URLSearchParams();
  for (const [k, v] of Object.entries(params)) {
    if (v !== undefined && v !== null && v !== "") {
      qs.set(k, String(v));
    }
  }
  const queryStr = qs.toString();
  return queryStr ? `${full}?${queryStr}` : full;
}

async function parseErrorMessage(res: Response): Promise<string> {
  try {
    const data = await res.json();
    if (typeof data?.detail === "string") return data.detail;
    if (Array.isArray(data?.detail) && data.detail[0]?.msg) {
      return String(data.detail[0].msg);
    }
    if (typeof data?.message === "string") return data.message;
  } catch {
    // Non-JSON response body
  }
  return `Request failed (${res.status})`;
}

async function request<T>(
  path: string,
  options: RequestInit = {},
  params?: Record<string, string | number | boolean | undefined | null>,
  authRequired = true
): Promise<T> {
  const headers = new Headers(options.headers);
  const token = tokenGetter();
  if (authRequired && token) {
    headers.set("Authorization", `Bearer ${token}`);
  }
  if (options.body && !(options.body instanceof FormData) && !(options.body instanceof URLSearchParams)) {
    if (!headers.has("Content-Type")) {
      headers.set("Content-Type", "application/json");
    }
  }

  const res = await fetch(buildUrl(path, params), { ...options, headers });
  if (!res.ok) {
    if (res.status === 401 && authRequired && unauthorizedHandler) {
      unauthorizedHandler();
    }
    throw new ApiError(res.status, await parseErrorMessage(res));
  }

  if (res.status === 204) {
    return undefined as T;
  }
  return (await res.json()) as T;
}

async function requestBlob(path: string): Promise<Blob> {
  const headers = new Headers();
  const token = tokenGetter();
  if (token) {
    headers.set("Authorization", `Bearer ${token}`);
  }
  const res = await fetch(buildUrl(path), { headers });
  if (!res.ok) {
    if (res.status === 401 && unauthorizedHandler) {
      unauthorizedHandler();
    }
    throw new ApiError(res.status, await parseErrorMessage(res));
  }
  return await res.blob();
}

export const api = {
  // Auth
  async register(email: string, full_name: string, password: string): Promise<User> {
    return request<User>(
      "/auth/register",
      {
        method: "POST",
        body: JSON.stringify({ email, full_name, password }),
      },
      undefined,
      false
    );
  },

  async login(email: string, password: string): Promise<TokenResponse> {
    const form = new URLSearchParams();
    form.set("username", email);
    form.set("password", password);
    return request<TokenResponse>(
      "/auth/login",
      {
        method: "POST",
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        body: form,
      },
      undefined,
      false
    );
  },

  async logout(): Promise<void> {
    await request("/auth/logout", { method: "POST" });
  },

  async getProfile(): Promise<User> {
    return request<User>("/auth/profile");
  },

  // Detection
  async detectUrl(url: string): Promise<DetectResponse> {
    return request<DetectResponse>("/detect", {
      method: "POST",
      body: JSON.stringify({ url }),
    });
  },

  async detectBatch(urls: string[]): Promise<BatchResponse> {
    return request<BatchResponse>("/detect/batch", {
      method: "POST",
      body: JSON.stringify({ urls }),
    });
  },

  // Stats & Protection
  async getMyStats(): Promise<MyStats> {
    return request<MyStats>("/stats/me");
  },

  async getMyDailyStats(days = 14): Promise<DailyStat[]> {
    return request<DailyStat[]>("/stats/me/daily", {}, { days });
  },

  async getProtectionStatus(): Promise<ProtectionStatus> {
    return request<ProtectionStatus>("/protection/status");
  },

  async enableProtection(): Promise<ProtectionStatus> {
    return request<ProtectionStatus>("/protection/enable", { method: "POST" });
  },

  async disableProtection(): Promise<ProtectionStatus> {
    return request<ProtectionStatus>("/protection/disable", { method: "POST" });
  },

  async updateProtectionPreferences(prefs: {
    block_phishing?: boolean;
    notify_suspicious?: boolean;
  }): Promise<ProtectionStatus> {
    return request<ProtectionStatus>("/protection/preferences", {
      method: "PATCH",
      body: JSON.stringify(prefs),
    });
  },

  // History
  async listHistory(params: {
    page?: number;
    page_size?: number;
    verdict?: Verdict | "";
    q?: string;
  }): Promise<PageResult<ScanItem>> {
    return request<PageResult<ScanItem>>("/history", {}, params);
  },

  async deleteHistory(scanId: string): Promise<void> {
    return request<void>(`/history/${encodeURIComponent(scanId)}`, { method: "DELETE" });
  },

  async downloadPdfReport(scanId: string): Promise<Blob> {
    return requestBlob(`/reports/pdf/${encodeURIComponent(scanId)}`);
  },

  // Alerts
  async listAlerts(params: {
    page?: number;
    page_size?: number;
    unread_only?: boolean;
  }): Promise<PageResult<AlertItem>> {
    return request<PageResult<AlertItem>>("/alerts", {}, params);
  },

  async markAlertRead(alertId: number): Promise<AlertItem> {
    return request<AlertItem>(`/alerts/${alertId}/read`, { method: "PATCH" });
  },

  // Devices
  async listDevices(): Promise<DeviceItem[]> {
    return request<DeviceItem[]>("/devices");
  },

  async registerDevice(payload: {
    name: string;
    platform: Platform;
    app_version?: string;
  }): Promise<DeviceItem> {
    return request<DeviceItem>("/devices/register", {
      method: "POST",
      body: JSON.stringify(payload),
    });
  },

  async deleteDevice(deviceId: string): Promise<void> {
    return request<void>(`/devices/${encodeURIComponent(deviceId)}`, { method: "DELETE" });
  },

  // False positives (user)
  async reportFalsePositive(scanId: string, comment?: string): Promise<FalsePositiveItem> {
    return request<FalsePositiveItem>("/false-positives", {
      method: "POST",
      body: JSON.stringify({ scan_id: scanId, comment: comment || null }),
    });
  },

  async listMyFalsePositives(page = 1, pageSize = 20): Promise<PageResult<FalsePositiveItem>> {
    return request<PageResult<FalsePositiveItem>>("/false-positives", {}, { page, page_size: pageSize });
  },

  // Admin
  async getAdminStats(): Promise<AdminStatistics> {
    return request<AdminStatistics>("/admin/statistics");
  },

  async getAdminDailyStats(days = 14): Promise<DailyStat[]> {
    return request<DailyStat[]>("/admin/statistics/daily", {}, { days });
  },

  async listAdminUsers(params: {
    page?: number;
    page_size?: number;
    q?: string;
  }): Promise<PageResult<AdminUserItem>> {
    return request<PageResult<AdminUserItem>>("/admin/users", {}, params);
  },

  async updateAdminUser(
    userId: number,
    payload: { is_active?: boolean; role?: Role }
  ): Promise<AdminUserItem> {
    return request<AdminUserItem>(`/admin/users/${userId}`, {
      method: "PATCH",
      body: JSON.stringify(payload),
    });
  },

  async listAdminThreats(params: {
    page?: number;
    page_size?: number;
    status?: ThreatStatus | "all";
    q?: string;
  }): Promise<PageResult<ThreatItem>> {
    return request<PageResult<ThreatItem>>("/admin/threats", {}, params);
  },

  async createAdminThreat(payload: {
    host: string;
    source: ThreatSource;
    confidence?: number;
    status: ThreatStatus;
  }): Promise<ThreatItem> {
    return request<ThreatItem>("/admin/threats", {
      method: "POST",
      body: JSON.stringify(payload),
    });
  },

  async updateAdminThreat(
    host: string,
    payload: { status?: ThreatStatus; source?: ThreatSource; confidence?: number }
  ): Promise<ThreatItem> {
    return request<ThreatItem>(`/admin/threats/${encodeURIComponent(host)}`, {
      method: "PATCH",
      body: JSON.stringify(payload),
    });
  },

  async getAdminDatasets(): Promise<DatasetOverview> {
    return request<DatasetOverview>("/admin/datasets");
  },

  async fetchAdminChart(category: "eda" | "model", filename: string): Promise<Blob> {
    return requestBlob(`/admin/datasets/charts/${category}/${encodeURIComponent(filename)}`);
  },

  async listModelVersions(): Promise<ModelVersionItem[]> {
    return request<ModelVersionItem[]>("/admin/model-versions");
  },

  async registerCurrentModel(payload: {
    version?: string;
    activate?: boolean;
    notes?: string;
  }): Promise<ModelVersionItem> {
    return request<ModelVersionItem>("/admin/model-versions/register-current", {
      method: "POST",
      body: JSON.stringify(payload),
    });
  },

  async listAdminFalsePositives(params: {
    page?: number;
    page_size?: number;
    status?: FalsePositiveStatus;
  }): Promise<PageResult<AdminFalsePositiveItem>> {
    return request<PageResult<AdminFalsePositiveItem>>("/admin/false-positives", {}, params);
  },

  async reviewFalsePositive(
    reportId: string,
    decision: "approved" | "rejected"
  ): Promise<AdminFalsePositiveItem> {
    return request<AdminFalsePositiveItem>(`/admin/false-positives/${encodeURIComponent(reportId)}`, {
      method: "PATCH",
      body: JSON.stringify({ decision }),
    });
  },

  async listAuditLogs(params: {
    page?: number;
    page_size?: number;
    action?: string;
    q?: string;
  }): Promise<PageResult<AuditLogItem>> {
    return request<PageResult<AuditLogItem>>("/admin/audit-logs", {}, params);
  },

  async analyzeDeep(
    url: string,
    includeLiveInspection = true,
    includePageFetch = true
  ): Promise<DeepAnalyzeResponse> {
    return request<DeepAnalyzeResponse>("/analyze/deep", {
      method: "POST",
      body: JSON.stringify({
        url,
        include_live_inspection: includeLiveInspection,
        include_page_fetch: includePageFetch,
      }),
    });
  },

  async analyzeMessage(
    channel: "email" | "sms" | "chat",
    text: string
  ): Promise<MessageAnalyzeResponse> {
    return request<MessageAnalyzeResponse>("/analyze/message", {
      method: "POST",
      body: JSON.stringify({ channel, text }),
    });
  },

  async syncThreatIntel(payload: {
    source: "urlhaus" | "phishtank" | "custom_list";
    live_fetch?: boolean;
    raw_payload?: string;
    confidence?: number;
  }): Promise<ThreatFeedRunItem> {
    return request<ThreatFeedRunItem>("/admin/threat-intel/sync", {
      method: "POST",
      body: JSON.stringify(payload),
    });
  },

  async listThreatIntelRuns(page = 1, pageSize = 10): Promise<PageResult<ThreatFeedRunItem>> {
    return request<PageResult<ThreatFeedRunItem>>("/admin/threat-intel/runs", {}, { page, page_size: pageSize });
  },

  async evaluateCandidateModel(payload: {
    dataset_relative_path?: string;
    max_rows?: number;
  }): Promise<ModelCandidateItem> {
    return request<ModelCandidateItem>("/admin/model-updates/evaluate", {
      method: "POST",
      body: JSON.stringify(payload),
    });
  },

  async listModelCandidates(page = 1, pageSize = 15): Promise<PageResult<ModelCandidateItem>> {
    return request<PageResult<ModelCandidateItem>>(
      "/admin/model-updates/candidates",
      {},
      { page, page_size: pageSize }
    );
  },

  async promoteCandidate(
    candidateId: string,
    payload: { force?: boolean; notes?: string }
  ): Promise<{ promoted_version: ModelVersionItem; backup_version: string }> {
    return request<{ promoted_version: ModelVersionItem; backup_version: string }>(
      `/admin/model-updates/${encodeURIComponent(candidateId)}/promote`,
      {
        method: "POST",
        body: JSON.stringify(payload),
      }
    );
  },

  async rollbackModelVersion(version: string): Promise<ModelVersionItem> {
    return request<ModelVersionItem>(
      `/admin/model-versions/${encodeURIComponent(version)}/rollback`,
      { method: "POST" }
    );
  },
};
