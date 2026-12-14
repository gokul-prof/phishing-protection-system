import React, { useCallback, useEffect, useState } from "react";
import { Download, Plus, Smartphone, Trash2 } from "lucide-react";
import { api, ApiError } from "../api/client";
import { StatusBadge, VerdictBadge } from "../components/Badge";
import { useLanguage } from "../context/LanguageContext";
import type { DeviceItem, FalsePositiveItem, Platform, ScanItem } from "../types/api";
import { formatDateTime, formatRiskScore } from "../utils/format";

export const DevicesReportsPage: React.FC = () => {
  const { t } = useLanguage();

  const [devices, setDevices] = useState<DeviceItem[]>([]);
  const [recentScans, setRecentScans] = useState<ScanItem[]>([]);
  const [myReports, setMyReports] = useState<FalsePositiveItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const [name, setName] = useState("");
  const [platform, setPlatform] = useState<Platform>("web");
  const [appVersion, setAppVersion] = useState("1.0.0");
  const [adding, setAdding] = useState(false);

  const loadData = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [devs, hist, fps] = await Promise.all([
        api.listDevices(),
        api.listHistory({ page: 1, page_size: 10 }),
        api.listMyFalsePositives(1, 10),
      ]);
      setDevices(devs);
      setRecentScans(hist.items);
      setMyReports(fps.items);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to load devices and reports");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadData();
  }, [loadData]);

  const handleRegister = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    setAdding(true);
    setError(null);
    setNotice(null);
    try {
      await api.registerDevice({
        name: name.trim(),
        platform,
        app_version: appVersion.trim() || undefined,
      });
      setName("");
      setNotice("Device registered successfully.");
      void loadData();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Unable to register device");
    } finally {
      setAdding(false);
    }
  };

  const handleDelete = async (deviceId: string) => {
    setError(null);
    try {
      await api.deleteDevice(deviceId);
      setNotice("Device removed.");
      void loadData();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Unable to remove device");
    }
  };

  const handleDownloadPdf = async (scanId: string) => {
    try {
      const blob = await api.downloadPdfReport(scanId);
      const url = URL.createObjectURL(blob);
      const a = document.createElement("a");
      a.href = url;
      a.download = `security-report-${scanId.slice(0, 8)}.pdf`;
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(url);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to download PDF");
    }
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1>{t.navDevices}</h1>
          <p>Manage linked devices (up to 10 per account) and download official scan PDF reports.</p>
        </div>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}
      {notice && <div className="notice notice-safe">{notice}</div>}

      <div className="grid-2">
        <div className="card">
          <div className="card-header">
            <h2 className="card-title">
              <Smartphone size={18} /> Register Device
            </h2>
          </div>
          <form onSubmit={handleRegister} style={{ display: "flex", flexDirection: "column", gap: 12 }}>
            <div className="form-field">
              <label htmlFor="dev-name">Device Name</label>
              <input
                id="dev-name"
                type="text"
                required
                maxLength={100}
                className="input"
                placeholder="Work Laptop Chrome / Pixel 8"
                value={name}
                onChange={(e) => setName(e.target.value)}
              />
            </div>

            <div className="grid-2">
              <div className="form-field">
                <label htmlFor="dev-platform">Platform</label>
                <select
                  id="dev-platform"
                  className="select"
                  value={platform}
                  onChange={(e) => setPlatform(e.target.value as Platform)}
                >
                  <option value="web">Web Dashboard</option>
                  <option value="android">Android</option>
                  <option value="ios">iOS</option>
                  <option value="extension">Browser Extension</option>
                </select>
              </div>
              <div className="form-field">
                <label htmlFor="dev-ver">App Version</label>
                <input
                  id="dev-ver"
                  type="text"
                  maxLength={20}
                  className="input"
                  value={appVersion}
                  onChange={(e) => setAppVersion(e.target.value)}
                />
              </div>
            </div>

            <div>
              <button type="submit" className="btn btn-primary" disabled={adding}>
                <Plus size={15} /> {adding ? "Registering..." : "Register Device"}
              </button>
            </div>
          </form>
        </div>

        <div className="card">
          <div className="card-header">
            <h2 className="card-title">Registered Devices ({devices.length}/10)</h2>
          </div>
          {loading ? (
            <div className="empty-state">Loading devices...</div>
          ) : devices.length === 0 ? (
            <div className="empty-state">No devices registered yet.</div>
          ) : (
            <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>Name</th>
                    <th>Platform</th>
                    <th>Version</th>
                    <th>Registered</th>
                    <th></th>
                  </tr>
                </thead>
                <tbody>
                  {devices.map((d) => (
                    <tr key={d.device_id}>
                      <td>
                        <strong>{d.name}</strong>
                      </td>
                      <td>
                        <StatusBadge status={d.platform} />
                      </td>
                      <td className="mono">{d.app_version || "—"}</td>
                      <td style={{ fontSize: "0.8rem", color: "var(--text-secondary)" }}>
                        {formatDateTime(d.registered_at)}
                      </td>
                      <td>
                        <button
                          type="button"
                          className="btn btn-sm btn-danger"
                          onClick={() => void handleDelete(d.device_id)}
                          aria-label={`Remove ${d.name}`}
                        >
                          <Trash2 size={13} />
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      </div>

      {/* Downloadable PDF Security Reports */}
      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <Download size={18} /> Downloadable Security Reports (PDF)
          </h2>
        </div>

        {recentScans.length === 0 ? (
          <div className="empty-state">Run a URL scan to generate downloadable PDF reports.</div>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th>Host</th>
                  <th>Verdict</th>
                  <th>Risk Score</th>
                  <th>Date</th>
                  <th>Export</th>
                </tr>
              </thead>
              <tbody>
                {recentScans.map((scan) => (
                  <tr key={scan.scan_id}>
                    <td className="mono">{scan.host}</td>
                    <td>
                      <VerdictBadge verdict={scan.verdict} />
                    </td>
                    <td className="mono">{formatRiskScore(scan.risk_score)}</td>
                    <td style={{ fontSize: "0.8rem", color: "var(--text-secondary)" }}>
                      {formatDateTime(scan.created_at)}
                    </td>
                    <td>
                      <button
                        type="button"
                        className="btn btn-sm"
                        onClick={() => void handleDownloadPdf(scan.scan_id)}
                      >
                        <Download size={13} /> Download PDF
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* My False Positive Submissions */}
      <div className="card">
        <div className="card-header">
          <h2 className="card-title">My False Positive Submissions</h2>
        </div>
        {myReports.length === 0 ? (
          <div className="empty-state" style={{ padding: "18px 12px" }}>
            No false-positive disputes submitted.
          </div>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th>Host</th>
                  <th>Status</th>
                  <th>Comment</th>
                  <th>Submitted</th>
                </tr>
              </thead>
              <tbody>
                {myReports.map((r) => (
                  <tr key={r.report_id}>
                    <td className="mono">{r.host}</td>
                    <td>
                      <StatusBadge status={r.status} />
                    </td>
                    <td style={{ color: "var(--text-secondary)" }}>{r.comment || "—"}</td>
                    <td style={{ fontSize: "0.8rem", color: "var(--text-secondary)" }}>
                      {formatDateTime(r.created_at)}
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
