import React, { useCallback, useEffect, useState } from "react";
import { Download, Flag, Search, Trash2 } from "lucide-react";
import { api, ApiError } from "../api/client";
import { VerdictBadge } from "../components/Badge";
import { Pagination } from "../components/Pagination";
import { useLanguage } from "../context/LanguageContext";
import type { ScanItem, Verdict } from "../types/api";
import { formatDateTime, formatRiskScore } from "../utils/format";

export const HistoryPage: React.FC = () => {
  const { t } = useLanguage();

  const [items, setItems] = useState<ScanItem[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const pageSize = 15;

  const [verdict, setVerdict] = useState<Verdict | "">("");
  const [searchInput, setSearchInput] = useState("");
  const [queryText, setQueryText] = useState("");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [message, setMessage] = useState<string | null>(null);

  const [fpTarget, setFpTarget] = useState<ScanItem | null>(null);
  const [fpComment, setFpComment] = useState("");
  const [fpSaving, setFpSaving] = useState(false);

  const loadHistory = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.listHistory({
        page,
        page_size: pageSize,
        verdict,
        q: queryText,
      });
      setItems(res.items);
      setTotal(res.total);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to load scan history");
    } finally {
      setLoading(false);
    }
  }, [page, verdict, queryText]);

  useEffect(() => {
    void loadHistory();
  }, [loadHistory]);

  const handleSearch = (e: React.FormEvent) => {
    e.preventDefault();
    setPage(1);
    setQueryText(searchInput.trim());
  };

  const handleDownloadPdf = async (scanId: string) => {
    try {
      const blob = await api.downloadPdfReport(scanId);
      const url = URL.createObjectURL(blob);
      const a = document.createElement("a");
      a.href = url;
      a.download = `scan-report-${scanId.slice(0, 8)}.pdf`;
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(url);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Unable to download PDF report");
    }
  };

  const handleDelete = async (scanId: string) => {
    try {
      await api.deleteHistory(scanId);
      setMessage("Scan record removed.");
      void loadHistory();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Unable to delete scan");
    }
  };

  const handleSubmitFp = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!fpTarget) return;
    setFpSaving(true);
    setError(null);
    try {
      await api.reportFalsePositive(fpTarget.scan_id, fpComment.trim());
      setMessage(`False positive report submitted for ${fpTarget.host}`);
      setFpTarget(null);
      setFpComment("");
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Unable to submit report");
    } finally {
      setFpSaving(false);
    }
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1>{t.navHistory}</h1>
          <p>Search checked URLs, download PDF reports, or flag false positives for admin review.</p>
        </div>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}
      {message && <div className="notice notice-safe">{message}</div>}

      <div className="card">
        <form onSubmit={handleSearch} className="toolbar">
          <div style={{ position: "relative", flex: 1, minWidth: 220 }}>
            <input
              type="text"
              className="input"
              placeholder="Search host or URL..."
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              aria-label="Search scan history"
            />
          </div>

          <select
            className="select"
            style={{ width: 170 }}
            aria-label="Filter by verdict"
            value={verdict}
            onChange={(e) => {
              setPage(1);
              setVerdict(e.target.value as Verdict | "");
            }}
          >
            <option value="">All Verdicts</option>
            <option value="legitimate">Safe</option>
            <option value="suspicious">Suspicious</option>
            <option value="phishing">Phishing</option>
          </select>

          <button type="submit" className="btn btn-primary">
            <Search size={15} /> Search
          </button>
        </form>

        {loading ? (
          <div className="empty-state">Loading scan history...</div>
        ) : items.length === 0 ? (
          <div className="empty-state">
            <h3>No scan history matching your filter</h3>
            <p>Check a URL from Overview or URL Scanner to populate history.</p>
          </div>
        ) : (
          <>
            <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>Host / URL</th>
                    <th>Verdict</th>
                    <th>Risk Score</th>
                    <th>Source</th>
                    <th>Checked At</th>
                    <th>Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map((item) => (
                    <tr key={item.scan_id}>
                      <td>
                        <div className="mono" style={{ fontWeight: 600 }}>
                          {item.host}
                        </div>
                        <div
                          className="truncate-url"
                          style={{ fontSize: "0.78rem", color: "var(--text-muted)" }}
                          title={item.url}
                        >
                          {item.url}
                        </div>
                      </td>
                      <td>
                        <VerdictBadge verdict={item.verdict} />
                      </td>
                      <td className="mono">{formatRiskScore(item.risk_score)}</td>
                      <td style={{ fontSize: "0.82rem", color: "var(--text-secondary)" }}>
                        {item.reason}
                      </td>
                      <td style={{ fontSize: "0.8rem", color: "var(--text-secondary)", whiteSpace: "nowrap" }}>
                        {formatDateTime(item.created_at)}
                      </td>
                      <td>
                        <div className="row-actions">
                          <button
                            type="button"
                            className="btn btn-sm"
                            onClick={() => void handleDownloadPdf(item.scan_id)}
                            title="Download PDF report"
                          >
                            <Download size={13} /> PDF
                          </button>
                          {item.verdict !== "legitimate" && (
                            <button
                              type="button"
                              className="btn btn-sm"
                              onClick={() => {
                                setFpTarget(item);
                                setFpComment("");
                              }}
                              title="Report false positive"
                            >
                              <Flag size={13} /> Report FP
                            </button>
                          )}
                          <button
                            type="button"
                            className="btn btn-sm btn-danger"
                            onClick={() => void handleDelete(item.scan_id)}
                            aria-label={`Delete scan ${item.host}`}
                          >
                            <Trash2 size={13} />
                          </button>
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            <Pagination
              page={page}
              pageSize={pageSize}
              total={total}
              onPageChange={setPage}
            />
          </>
        )}
      </div>

      {fpTarget && (
        <div className="modal-backdrop" role="dialog" aria-modal="true" aria-label="Report false positive">
          <div className="modal-panel">
            <h2 style={{ margin: 0, fontSize: "1.1rem" }}>Report False Positive</h2>
            <p style={{ margin: 0, fontSize: "0.86rem", color: "var(--text-secondary)" }}>
              Host: <strong className="mono">{fpTarget.host}</strong>
            </p>
            <form onSubmit={handleSubmitFp} style={{ display: "flex", flexDirection: "column", gap: 12 }}>
              <div className="form-field">
                <label htmlFor="fp-comment">Why do you believe this domain is legitimate?</label>
                <textarea
                  id="fp-comment"
                  className="textarea"
                  rows={3}
                  maxLength={500}
                  placeholder="Optional details for the security review team..."
                  value={fpComment}
                  onChange={(e) => setFpComment(e.target.value)}
                />
              </div>
              <div style={{ display: "flex", justifyContent: "flex-end", gap: 10 }}>
                <button
                  type="button"
                  className="btn"
                  onClick={() => setFpTarget(null)}
                >
                  Cancel
                </button>
                <button type="submit" className="btn btn-primary" disabled={fpSaving}>
                  {fpSaving ? "Submitting..." : "Submit Report"}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </>
  );
};
