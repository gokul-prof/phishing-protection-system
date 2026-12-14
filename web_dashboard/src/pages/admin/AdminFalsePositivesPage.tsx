import React, { useCallback, useEffect, useState } from "react";
import { Check, X } from "lucide-react";
import { api, ApiError } from "../../api/client";
import { StatusBadge } from "../../components/Badge";
import { Pagination } from "../../components/Pagination";
import type { AdminFalsePositiveItem, FalsePositiveStatus } from "../../types/api";
import { formatDateTime } from "../../utils/format";

export const AdminFalsePositivesPage: React.FC = () => {
  const [items, setItems] = useState<AdminFalsePositiveItem[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const pageSize = 15;
  const [statusFilter, setStatusFilter] = useState<FalsePositiveStatus>("pending");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const loadReports = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.listAdminFalsePositives({
        page,
        page_size: pageSize,
        status: statusFilter,
      });
      setItems(res.items);
      setTotal(res.total);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to load false-positive reports");
    } finally {
      setLoading(false);
    }
  }, [page, statusFilter]);

  useEffect(() => {
    void loadReports();
  }, [loadReports]);

  const handleReview = async (reportId: string, decision: "approved" | "rejected") => {
    setError(null);
    setNotice(null);
    try {
      const reviewed = await api.reviewFalsePositive(reportId, decision);
      setNotice(`Marked ${reviewed.host} report as ${decision}.`);
      void loadReports();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Unable to submit review");
    }
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1>False-Positive Review Queue</h1>
          <p>Approve legitimate domains to mark them safe in the threat database, or reject invalid disputes.</p>
        </div>
        <select
          className="select"
          style={{ width: 170 }}
          aria-label="Filter report status"
          value={statusFilter}
          onChange={(e) => {
            setPage(1);
            setStatusFilter(e.target.value as FalsePositiveStatus);
          }}
        >
          <option value="pending">Pending</option>
          <option value="approved">Approved</option>
          <option value="rejected">Rejected</option>
        </select>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}
      {notice && <div className="notice notice-safe">{notice}</div>}

      <div className="card">
        {loading ? (
          <div className="empty-state">Loading false-positive queue...</div>
        ) : items.length === 0 ? (
          <div className="empty-state">No {statusFilter} false-positive reports.</div>
        ) : (
          <>
            <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>Host</th>
                    <th>User ID</th>
                    <th>Status</th>
                    <th>Comment</th>
                    <th>Submitted</th>
                    <th>Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map((r) => (
                    <tr key={r.report_id}>
                      <td className="mono">{r.host}</td>
                      <td className="mono">#{r.user_id}</td>
                      <td>
                        <StatusBadge status={r.status} />
                      </td>
                      <td style={{ color: "var(--text-secondary)" }}>{r.comment || "—"}</td>
                      <td style={{ fontSize: "0.8rem", color: "var(--text-secondary)" }}>
                        {formatDateTime(r.created_at)}
                      </td>
                      <td>
                        {r.status === "pending" ? (
                          <div className="row-actions">
                            <button
                              type="button"
                              className="btn btn-sm btn-safe"
                              onClick={() => void handleReview(r.report_id, "approved")}
                            >
                              <Check size={13} /> Approve
                            </button>
                            <button
                              type="button"
                              className="btn btn-sm btn-danger"
                              onClick={() => void handleReview(r.report_id, "rejected")}
                            >
                              <X size={13} /> Reject
                            </button>
                          </div>
                        ) : (
                          <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>
                            Reviewed {formatDateTime(r.reviewed_at)}
                          </span>
                        )}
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
