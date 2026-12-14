import React, { useCallback, useEffect, useState } from "react";
import { Search } from "lucide-react";
import { api, ApiError } from "../../api/client";
import { Pagination } from "../../components/Pagination";
import type { AuditLogItem } from "../../types/api";
import { formatDateTime } from "../../utils/format";

export const AdminAuditLogsPage: React.FC = () => {
  const [items, setItems] = useState<AuditLogItem[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const pageSize = 20;
  const [actionFilter, setActionFilter] = useState("");
  const [searchInput, setSearchInput] = useState("");
  const [q, setQ] = useState("");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const loadLogs = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.listAuditLogs({
        page,
        page_size: pageSize,
        action: actionFilter || undefined,
        q,
      });
      setItems(res.items);
      setTotal(res.total);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to load audit logs");
    } finally {
      setLoading(false);
    }
  }, [page, actionFilter, q]);

  useEffect(() => {
    void loadLogs();
  }, [loadLogs]);

  const handleSearch = (e: React.FormEvent) => {
    e.preventDefault();
    setPage(1);
    setQ(searchInput.trim());
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1>Security Audit Logs</h1>
          <p>Immutable trail of authentication events, false-positive reviews, and admin operations.</p>
        </div>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}

      <div className="card">
        <form onSubmit={handleSearch} className="toolbar">
          <input
            type="text"
            className="input toolbar-grow"
            placeholder="Search action, target host/email, or detail..."
            value={searchInput}
            onChange={(e) => setSearchInput(e.target.value)}
            aria-label="Search audit logs"
          />
          <select
            className="select"
            style={{ width: 200 }}
            aria-label="Filter by audit action"
            value={actionFilter}
            onChange={(e) => {
              setPage(1);
              setActionFilter(e.target.value);
            }}
          >
            <option value="">All Actions</option>
            <option value="login_success">login_success</option>
            <option value="login_failed">login_failed</option>
            <option value="register">register</option>
            <option value="fp_report">fp_report</option>
            <option value="admin_update_user">admin_update_user</option>
            <option value="admin_add_threat">admin_add_threat</option>
            <option value="admin_update_threat">admin_update_threat</option>
            <option value="admin_review_fp">admin_review_fp</option>
            <option value="register_model">register_model</option>
          </select>
          <button type="submit" className="btn btn-primary">
            <Search size={15} /> Search
          </button>
        </form>

        {loading ? (
          <div className="empty-state">Loading audit logs...</div>
        ) : items.length === 0 ? (
          <div className="empty-state">No audit logs found matching the current filter.</div>
        ) : (
          <>
            <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>ID</th>
                    <th>Action</th>
                    <th>User ID</th>
                    <th>Target</th>
                    <th>Detail</th>
                    <th>IP</th>
                    <th>Timestamp</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map((log) => (
                    <tr key={log.id}>
                      <td className="mono">#{log.id}</td>
                      <td>
                        <span className="badge badge-accent mono">{log.action}</span>
                      </td>
                      <td className="mono">{log.user_id !== null ? `#${log.user_id}` : "—"}</td>
                      <td className="mono">{log.target || "—"}</td>
                      <td style={{ fontSize: "0.82rem", color: "var(--text-secondary)" }}>
                        {log.detail || "—"}
                      </td>
                      <td className="mono">{log.ip_address || "—"}</td>
                      <td style={{ fontSize: "0.8rem", color: "var(--text-secondary)", whiteSpace: "nowrap" }}>
                        {formatDateTime(log.created_at)}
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
