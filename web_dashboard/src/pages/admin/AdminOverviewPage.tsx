import React, { useCallback, useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { Activity, ShieldAlert, Smartphone, Users } from "lucide-react";
import { api, ApiError } from "../../api/client";
import { StatusBadge } from "../../components/Badge";
import { DailyTrendChart, VerdictDonutChart } from "../../components/Charts";
import type { AdminStatistics, DailyStat, ThreatItem } from "../../types/api";
import { formatDateTime, formatPercent } from "../../utils/format";

export const AdminOverviewPage: React.FC = () => {
  const [stats, setStats] = useState<AdminStatistics | null>(null);
  const [daily, setDaily] = useState<DailyStat[]>([]);
  const [threats, setThreats] = useState<ThreatItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const loadData = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [s, d, t] = await Promise.all([
        api.getAdminStats(),
        api.getAdminDailyStats(14),
        api.listAdminThreats({ page: 1, page_size: 6, status: "active" }),
      ]);
      setStats(s);
      setDaily(d);
      setThreats(t.items);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to load admin overview");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  if (loading) {
    return <div className="card">Loading admin analytics...</div>;
  }

  return (
    <>
      <div className="page-header">
        <div>
          <h1>Admin Console Overview</h1>
          <p>System-wide telemetry across users, registered devices, threat feeds, and detections.</p>
        </div>
        <button type="button" className="btn btn-sm" onClick={() => void loadData()}>
          Refresh
        </button>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}

      <div className="grid-kpi">
        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Total Registered Users</span>
            <Users size={16} />
          </div>
          <div className="kpi-value">{stats?.total_users ?? 0}</div>
          <div className="kpi-sub">Active accounts: {stats?.active_users ?? 0}</div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Active Devices</span>
            <Smartphone size={16} />
          </div>
          <div className="kpi-value">{stats?.total_devices ?? 0}</div>
          <div className="kpi-sub">Last 24h scans: {stats?.scans_last_24h ?? 0}</div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Total Phishing Detections</span>
            <ShieldAlert size={16} />
          </div>
          <div className="kpi-value" style={{ color: "var(--danger)" }}>
            {stats?.scans_by_verdict?.phishing ?? 0}
          </div>
          <div className="kpi-sub">
            Suspicious: {stats?.scans_by_verdict?.suspicious ?? 0} · Unread alerts: {stats?.unread_alerts ?? 0}
          </div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Legitimate URL Detections</span>
            <Activity size={16} />
          </div>
          <div className="kpi-value" style={{ color: "var(--safe)" }}>
            {stats?.scans_by_verdict?.legitimate ?? 0}
          </div>
          <div className="kpi-sub">Total scans processed: {stats?.total_scans ?? 0}</div>
        </div>
      </div>

      <div className="grid-2">
        <div className="card">
          <div className="card-header">
            <h2 className="card-title">System Verdict Breakdown</h2>
          </div>
          <VerdictDonutChart
            legitimate={stats?.scans_by_verdict?.legitimate ?? 0}
            suspicious={stats?.scans_by_verdict?.suspicious ?? 0}
            phishing={stats?.scans_by_verdict?.phishing ?? 0}
          />
        </div>

        <div className="card">
          <div className="card-header">
            <h2 className="card-title">14-Day Global Scan Volume</h2>
          </div>
          <DailyTrendChart data={daily} />
        </div>
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">Recent Active Threat Records</h2>
          <Link to="/admin/threats" style={{ fontSize: "0.84rem" }}>
            Manage threat database →
          </Link>
        </div>
        {threats.length === 0 ? (
          <div className="empty-state">No active threat hosts recorded yet.</div>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th>Host</th>
                  <th>Source</th>
                  <th>Status</th>
                  <th>Detections</th>
                  <th>Confidence</th>
                  <th>Last Seen</th>
                </tr>
              </thead>
              <tbody>
                {threats.map((item) => (
                  <tr key={item.host}>
                    <td className="mono">{item.host}</td>
                    <td>{item.source}</td>
                    <td>
                      <StatusBadge status={item.status} />
                    </td>
                    <td className="mono">{item.detections}</td>
                    <td className="mono">
                      {item.confidence !== null ? formatPercent(item.confidence) : "—"}
                    </td>
                    <td style={{ fontSize: "0.8rem", color: "var(--text-secondary)" }}>
                      {formatDateTime(item.last_seen_at)}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </>
  );
};
