import React, { useCallback, useEffect, useState } from "react";
import { Check, Download } from "lucide-react";
import { api, ApiError } from "../api/client";
import { Pagination } from "../components/Pagination";
import { useLanguage } from "../context/LanguageContext";
import type { AlertItem } from "../types/api";
import { formatDateTime } from "../utils/format";

export const AlertsPage: React.FC = () => {
  const { t } = useLanguage();
  const [items, setItems] = useState<AlertItem[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const pageSize = 15;
  const [unreadOnly, setUnreadOnly] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const loadAlerts = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.listAlerts({
        page,
        page_size: pageSize,
        unread_only: unreadOnly,
      });
      setItems(res.items);
      setTotal(res.total);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to load alerts");
    } finally {
      setLoading(false);
    }
  }, [page, unreadOnly]);

  useEffect(() => {
    void loadAlerts();
  }, [loadAlerts]);

  const handleMarkRead = async (id: number) => {
    try {
      await api.markAlertRead(id);
      void loadAlerts();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to mark alert read");
    }
  };

  const handlePdf = async (scanId: string) => {
    try {
      const blob = await api.downloadPdfReport(scanId);
      const url = URL.createObjectURL(blob);
      const a = document.createElement("a");
      a.href = url;
      a.download = `alert-scan-${scanId.slice(0, 8)}.pdf`;
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(url);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Report unavailable for this alert");
    }
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1>{t.navAlerts}</h1>
          <p>Real-time warnings triggered from URL scans and mobile protection sync.</p>
        </div>
        <label style={{ display: "inline-flex", alignItems: "center", gap: 8, fontSize: "0.9rem" }}>
          <input
            type="checkbox"
            checked={unreadOnly}
            onChange={(e) => {
              setPage(1);
              setUnreadOnly(e.target.checked);
            }}
          />
          Unread only
        </label>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}

      <div className="card">
        {loading ? (
          <div className="empty-state">Loading alerts...</div>
        ) : items.length === 0 ? (
          <div className="empty-state">
            <h3>No alerts found</h3>
            <p>{unreadOnly ? "All alerts are already marked read." : "No threat alerts triggered yet."}</p>
          </div>
        ) : (
          <>
            <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>Severity</th>
                    <th>Alert</th>
                    <th>Status</th>
                    <th>Created</th>
                    <th>Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map((alert) => (
                    <tr key={alert.id}>
                      <td>
                        <span
                          className={`badge ${
                            alert.severity === "critical" || alert.severity === "high"
                              ? "badge-danger"
                              : "badge-warn"
                          }`}
                        >
                          {alert.severity === "critical" ? "EMERGENCY" : alert.severity}
                        </span>
                      </td>
                      <td>
                        <div style={{ fontWeight: 600 }}>{alert.title}</div>
                        <div style={{ fontSize: "0.82rem", color: "var(--text-secondary)" }}>
                          {alert.message}
                        </div>
                      </td>
                      <td>
                        <span className={`badge ${alert.is_read ? "badge-neutral" : "badge-accent"}`}>
                          {alert.is_read ? "Read" : "Unread"}
                        </span>
                      </td>
                      <td style={{ fontSize: "0.8rem", color: "var(--text-secondary)", whiteSpace: "nowrap" }}>
                        {formatDateTime(alert.created_at)}
                      </td>
                      <td>
                        <div className="row-actions">
                          {!alert.is_read && (
                            <button
                              type="button"
                              className="btn btn-sm"
                              onClick={() => void handleMarkRead(alert.id)}
                            >
                              <Check size={13} /> Mark read
                            </button>
                          )}
                          <button
                            type="button"
                            className="btn btn-sm"
                            onClick={() => void handlePdf(alert.scan_id)}
                          >
                            <Download size={13} /> PDF
                          </button>
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            <Pagination page={page} pageSize={pageSize} total={total} onPageChange={setPage} />
          </>
        )}
      </div>
    </>
  );
};
