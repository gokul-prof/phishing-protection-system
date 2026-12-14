import React, { useCallback, useEffect, useState } from "react";
import { Link } from "react-router-dom";
import {
  Activity,
  Bell,
  Check,
  Download,
  Info,
  Search,
  ShieldCheck,
  ShieldOff,
  Smartphone,
} from "lucide-react";
import { api, ApiError } from "../api/client";
import { StatusBadge, VerdictBadge } from "../components/Badge";
import { DailyTrendChart, VerdictDonutChart } from "../components/Charts";
import { useLanguage } from "../context/LanguageContext";
import type {
  AlertItem,
  DailyStat,
  DetectResponse,
  DeviceItem,
  MyStats,
  ProtectionStatus,
} from "../types/api";
import { formatDateTime, formatRiskScore } from "../utils/format";
import { calculateSecurityPosture } from "../utils/securityScore";

export const UserOverviewPage: React.FC = () => {
  const { t } = useLanguage();

  const [stats, setStats] = useState<MyStats | null>(null);
  const [daily, setDaily] = useState<DailyStat[]>([]);
  const [protection, setProtection] = useState<ProtectionStatus | null>(null);
  const [alerts, setAlerts] = useState<AlertItem[]>([]);
  const [devices, setDevices] = useState<DeviceItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [toggling, setToggling] = useState(false);

  const [quickUrl, setQuickUrl] = useState("");
  const [checking, setChecking] = useState(false);
  const [quickResult, setQuickResult] = useState<DetectResponse | null>(null);
  const [quickError, setQuickError] = useState<string | null>(null);

  const loadAll = useCallback(async () => {
    setError(null);
    try {
      const [s, d, p, a, dev] = await Promise.all([
        api.getMyStats(),
        api.getMyDailyStats(14),
        api.getProtectionStatus(),
        api.listAlerts({ page: 1, page_size: 5 }),
        api.listDevices(),
      ]);
      setStats(s);
      setDaily(d);
      setProtection(p);
      setAlerts(a.items);
      setDevices(dev);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to load dashboard overview");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadAll();
  }, [loadAll]);

  const handleToggleProtection = async () => {
    if (!protection) return;
    setToggling(true);
    try {
      const next = protection.enabled
        ? await api.disableProtection()
        : await api.enableProtection();
      setProtection(next);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Unable to update protection state");
    } finally {
      setToggling(false);
    }
  };

  const handlePrefChange = async (key: "block_phishing" | "notify_suspicious", val: boolean) => {
    try {
      const next = await api.updateProtectionPreferences({ [key]: val });
      setProtection(next);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Unable to update preference");
    }
  };

  const handleQuickScan = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!quickUrl.trim()) return;
    setQuickError(null);
    setChecking(true);
    try {
      const res = await api.detectUrl(quickUrl.trim());
      setQuickResult(res);
      void loadAll();
    } catch (err) {
      setQuickError(err instanceof ApiError ? err.detail : "URL check failed");
    } finally {
      setChecking(false);
    }
  };

  const handleMarkAlertRead = async (id: number) => {
    try {
      await api.markAlertRead(id);
      setAlerts((prev) => prev.map((a) => (a.id === id ? { ...a, is_read: true } : a)));
      setStats((prev) =>
        prev ? { ...prev, unread_alerts: Math.max(0, prev.unread_alerts - 1) } : prev
      );
    } catch {
      // keep existing UI state
    }
  };

  const handleDownloadPdf = async (scanId: string) => {
    const blob = await api.downloadPdfReport(scanId);
    const url = URL.createObjectURL(blob);
    const link = document.createElement("a");
    link.href = url;
    link.download = `scan-report-${scanId.slice(0, 8)}.pdf`;
    document.body.appendChild(link);
    link.click();
    link.remove();
    URL.revokeObjectURL(url);
  };

  const posture = calculateSecurityPosture(protection, stats, devices.length);

  if (loading) {
    return <div className="card">Loading security overview...</div>;
  }

  return (
    <>
      <div className="page-header">
        <div>
          <h1>{t.navOverview}</h1>
          <p>{t.platformLimitationsNote}</p>
        </div>
        <button type="button" className="btn btn-sm" onClick={() => void loadAll()}>
          Refresh
        </button>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}

      {/* Top row: Protection status + Security Score */}
      <div className="grid-2">
        <div className="card" style={{ display: "flex", flexDirection: "column", gap: 14 }}>
          <div className="card-header" style={{ marginBottom: 0 }}>
            <h2 className="card-title">
              {protection?.enabled ? (
                <ShieldCheck size={19} style={{ color: "var(--safe)" }} />
              ) : (
                <ShieldOff size={19} style={{ color: "var(--warn)" }} />
              )}
              {protection?.enabled ? t.protectionActive : t.protectionPaused}
            </h2>
            <StatusBadge status={protection?.enabled ? "active" : "disabled"} />
          </div>

          <p style={{ margin: 0, fontSize: "0.87rem", color: "var(--text-secondary)" }}>
            {protection?.note}
          </p>

          <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
            <label style={{ display: "flex", alignItems: "center", gap: 8, fontSize: "0.88rem" }}>
              <input
                type="checkbox"
                checked={Boolean(protection?.block_phishing)}
                onChange={(e) => void handlePrefChange("block_phishing", e.target.checked)}
              />
              Block known phishing domains
            </label>
            <label style={{ display: "flex", alignItems: "center", gap: 8, fontSize: "0.88rem" }}>
              <input
                type="checkbox"
                checked={Boolean(protection?.notify_suspicious)}
                onChange={(e) => void handlePrefChange("notify_suspicious", e.target.checked)}
              />
              Notify on suspicious destinations
            </label>
          </div>

          <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 12, marginTop: "auto" }}>
            <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>
              Updated: {formatDateTime(protection?.updated_at)}
            </span>
            <button
              type="button"
              className={`btn ${protection?.enabled ? "btn-danger" : "btn-safe"}`}
              disabled={toggling}
              onClick={() => void handleToggleProtection()}
            >
              {protection?.enabled ? t.disableProtection : t.enableProtection}
            </button>
          </div>
        </div>

        <div className="card" style={{ display: "flex", flexDirection: "column", gap: 12 }}>
          <div className="card-header" style={{ marginBottom: 0 }}>
            <h2 className="card-title">
              <Activity size={18} style={{ color: "var(--accent)" }} />
              {t.securityPostureTitle}
            </h2>
            <span
              className={`badge ${
                posture.score >= 80
                  ? "badge-safe"
                  : posture.score >= 55
                    ? "badge-warn"
                    : "badge-danger"
              }`}
            >
              {posture.score}/100 · {posture.label}
            </span>
          </div>

          <div className="factor-list">
            {posture.factors.map((f) => (
              <div key={f.id} className="factor-row" title={f.detail}>
                <div className="factor-head">
                  <span>{f.label}</span>
                  <span className="mono" style={{ color: "var(--text-secondary)" }}>
                    {f.points}/{f.maxPoints}
                  </span>
                </div>
                <div className="progress-track">
                  <div
                    className="progress-fill"
                    style={{
                      width: `${Math.round((f.points / f.maxPoints) * 100)}%`,
                      background: f.healthy ? "var(--safe)" : "var(--warn)",
                    }}
                  />
                </div>
              </div>
            ))}
          </div>

          <div className="notice" style={{ padding: "8px 10px", fontSize: "0.78rem" }}>
            <Info size={14} style={{ flexShrink: 0, marginTop: 2 }} />
            <span>{t.securityPostureDisclaimer}</span>
          </div>
        </div>
      </div>

      {/* KPI Row */}
      <div className="grid-kpi">
        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Total Scans</span>
          </div>
          <div className="kpi-value">{stats?.total_scans ?? 0}</div>
          <div className="kpi-sub">Last 7 days: {stats?.scans_last_7_days ?? 0}</div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Phishing Blocked / Flagged</span>
          </div>
          <div className="kpi-value" style={{ color: "var(--danger)" }}>
            {stats?.scans_by_verdict?.phishing ?? 0}
          </div>
          <div className="kpi-sub">Suspicious: {stats?.scans_by_verdict?.suspicious ?? 0}</div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Unread Alerts</span>
          </div>
          <div className="kpi-value" style={{ color: (stats?.unread_alerts ?? 0) > 0 ? "var(--warn)" : "var(--safe)" }}>
            {stats?.unread_alerts ?? 0}
          </div>
          <div className="kpi-sub">
            <Link to="/alerts">Open alert feed →</Link>
          </div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Protected Devices</span>
          </div>
          <div className="kpi-value">{devices.length}</div>
          <div className="kpi-sub">
            <Link to="/devices">Manage devices →</Link>
          </div>
        </div>
      </div>

      {/* Quick URL Check */}
      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <Search size={18} style={{ color: "var(--accent)" }} />
            {t.quickCheckTitle}
          </h2>
          <Link to="/scan" style={{ fontSize: "0.84rem" }}>
            Batch scanner →
          </Link>
        </div>

        <form onSubmit={handleQuickScan} className="toolbar" style={{ marginBottom: 10 }}>
          <input
            type="text"
            className="input toolbar-grow"
            placeholder="https://example.com/login"
            value={quickUrl}
            onChange={(e) => setQuickUrl(e.target.value)}
            aria-label="URL to analyze"
          />
          <button type="submit" className="btn btn-primary" disabled={checking}>
            {checking ? t.checking : t.checkUrlButton}
          </button>
        </form>

        {quickError && <div className="notice notice-danger">{quickError}</div>}

        {quickResult && (
          <div
            className={`notice ${
              quickResult.verdict === "phishing"
                ? "notice-danger"
                : quickResult.verdict === "suspicious"
                  ? "notice-warn"
                  : "notice-safe"
            }`}
            style={{ justifyContent: "space-between", alignItems: "center", flexWrap: "wrap" }}
          >
            <div style={{ display: "flex", flexDirection: "column", gap: 4 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 10, flexWrap: "wrap" }}>
                <VerdictBadge verdict={quickResult.verdict} />
                <strong className="mono">{quickResult.host}</strong>
                <span>Risk score: {formatRiskScore(quickResult.risk_score)}</span>
              </div>
              <div style={{ fontSize: "0.82rem" }}>
                {quickResult.reason} · Model: {quickResult.model_name}
              </div>
              <div style={{ fontSize: "0.76rem", color: "var(--text-secondary)" }}>
                {quickResult.disclaimer}
              </div>
            </div>
            {quickResult.scan_id && (
              <button
                type="button"
                className="btn btn-sm"
                onClick={() => void handleDownloadPdf(quickResult.scan_id!)}
              >
                <Download size={14} /> PDF Report
              </button>
            )}
          </div>
        )}
      </div>

      {/* Charts */}
      <div className="grid-2">
        <div className="card">
          <div className="card-header">
            <h2 className="card-title">{t.threatStatsTitle}</h2>
          </div>
          <VerdictDonutChart
            legitimate={stats?.scans_by_verdict?.legitimate ?? 0}
            suspicious={stats?.scans_by_verdict?.suspicious ?? 0}
            phishing={stats?.scans_by_verdict?.phishing ?? 0}
          />
        </div>

        <div className="card">
          <div className="card-header">
            <h2 className="card-title">14-Day Scan Activity</h2>
          </div>
          <DailyTrendChart data={daily} />
        </div>
      </div>

      {/* Recent Alerts + Devices */}
      <div className="grid-2">
        <div className="card">
          <div className="card-header">
            <h2 className="card-title">
              <Bell size={17} /> {t.recentAlertsTitle}
            </h2>
            <Link to="/alerts" style={{ fontSize: "0.84rem" }}>
              View all
            </Link>
          </div>

          {alerts.length === 0 ? (
            <div className="empty-state" style={{ padding: "18px 10px" }}>
              No security alerts triggered yet.
            </div>
          ) : (
            <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
              {alerts.map((alert) => (
                <div
                  key={alert.id}
                  style={{
                    padding: "10px 12px",
                    borderRadius: 10,
                    border: "1px solid var(--border-color)",
                    background: alert.is_read ? "transparent" : "var(--bg-surface-elevated)",
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "center",
                    gap: 10,
                  }}
                >
                  <div style={{ minWidth: 0 }}>
                    <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                      <span
                        className={`badge ${
                          alert.severity === "high" ? "badge-danger" : "badge-warn"
                        }`}
                      >
                        {alert.severity}
                      </span>
                      <strong style={{ fontSize: "0.88rem" }}>{alert.title}</strong>
                    </div>
                    <div
                      style={{
                        fontSize: "0.8rem",
                        color: "var(--text-secondary)",
                        marginTop: 3,
                        wordBreak: "break-word",
                      }}
                    >
                      {alert.message}
                    </div>
                  </div>
                  {!alert.is_read && (
                    <button
                      type="button"
                      className="btn btn-sm"
                      onClick={() => void handleMarkAlertRead(alert.id)}
                      title="Mark alert as read"
                    >
                      <Check size={14} /> Read
                    </button>
                  )}
                </div>
              ))}
            </div>
          )}
        </div>

        <div className="card">
          <div className="card-header">
            <h2 className="card-title">
              <Smartphone size={17} /> Device Status
            </h2>
            <Link to="/devices" style={{ fontSize: "0.84rem" }}>
              Manage
            </Link>
          </div>

          {devices.length === 0 ? (
            <div className="empty-state" style={{ padding: "18px 10px" }}>
              No devices registered yet. Add your browser, Android, or iOS device under Devices.
            </div>
          ) : (
            <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>Device</th>
                    <th>Platform</th>
                    <th>Last Seen</th>
                  </tr>
                </thead>
                <tbody>
                  {devices.slice(0, 5).map((d) => (
                    <tr key={d.device_id}>
                      <td>
                        <strong>{d.name}</strong>
                      </td>
                      <td>
                        <StatusBadge status={d.platform} />
                      </td>
                      <td style={{ color: "var(--text-secondary)", fontSize: "0.8rem" }}>
                        {formatDateTime(d.last_seen_at)}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      </div>
    </>
  );
};
