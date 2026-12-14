import React, { useCallback, useEffect, useState } from "react";
import { Plus, RefreshCw, Search } from "lucide-react";
import { api, ApiError } from "../../api/client";
import { StatusBadge } from "../../components/Badge";
import { Pagination } from "../../components/Pagination";
import type { ThreatFeedRunItem, ThreatItem, ThreatSource, ThreatStatus } from "../../types/api";
import { formatDateTime, formatPercent } from "../../utils/format";

export const AdminThreatsPage: React.FC = () => {
  const [items, setItems] = useState<ThreatItem[]>([]);
  const [feedRuns, setFeedRuns] = useState<ThreatFeedRunItem[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const pageSize = 15;

  const [statusFilter, setStatusFilter] = useState<ThreatStatus | "all">("active");
  const [searchInput, setSearchInput] = useState("");
  const [q, setQ] = useState("");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const [newHost, setNewHost] = useState("");
  const [newSource, setNewSource] = useState<ThreatSource>("admin");
  const [newConfidence, setNewConfidence] = useState("0.95");
  const [creating, setCreating] = useState(false);

  const [feedSource, setFeedSource] = useState<"urlhaus" | "phishtank" | "custom_list">("urlhaus");
  const [feedText, setFeedText] = useState("");
  const [liveFetch, setLiveFetch] = useState(false);
  const [syncingFeed, setSyncingFeed] = useState(false);

  const loadThreats = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [res, runs] = await Promise.all([
        api.listAdminThreats({
          page,
          page_size: pageSize,
          status: statusFilter,
          q,
        }),
        api.listThreatIntelRuns(1, 5),
      ]);
      setItems(res.items);
      setTotal(res.total);
      setFeedRuns(runs.items);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to load threat database");
    } finally {
      setLoading(false);
    }
  }, [page, statusFilter, q]);

  useEffect(() => {
    void loadThreats();
  }, [loadThreats]);

  const handleSearch = (e: React.FormEvent) => {
    e.preventDefault();
    setPage(1);
    setQ(searchInput.trim());
  };

  const handleAddThreat = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newHost.trim()) return;
    setCreating(true);
    setError(null);
    setNotice(null);
    try {
      const conf = Number(newConfidence);
      const created = await api.createAdminThreat({
        host: newHost.trim(),
        source: newSource,
        confidence: Number.isNaN(conf) ? 0.95 : Math.max(0, Math.min(1, conf)),
        status: "active",
      });
      setNewHost("");
      setNotice(`Added threat host ${created.host}`);
      void loadThreats();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to add threat host");
    } finally {
      setCreating(false);
    }
  };

  const handleStatusChange = async (host: string, nextStatus: ThreatStatus) => {
    setError(null);
    setNotice(null);
    try {
      const updated = await api.updateAdminThreat(host, { status: nextStatus });
      setNotice(`Updated ${updated.host} to ${updated.status}`);
      void loadThreats();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to update threat host");
    }
  };

  const handleSyncFeed = async (e: React.FormEvent) => {
    e.preventDefault();
    setSyncingFeed(true);
    setError(null);
    setNotice(null);
    try {
      const run = await api.syncThreatIntel({
        source: feedSource,
        live_fetch: liveFetch && feedSource !== "custom_list",
        raw_payload: feedText.trim() || undefined,
      });
      if (run.status === "failed") {
        setError(run.error_message || "Threat feed sync failed");
      } else {
        setNotice(
          `Synced ${run.source}: +${run.added_count} added, ${run.updated_count} updated, ${run.skipped_count} skipped.`
        );
        setFeedText("");
      }
      void loadThreats();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Unable to trigger threat feed sync");
    } finally {
      setSyncingFeed(false);
    }
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1>Threat Database Management</h1>
          <p>Inspect malicious hosts aggregated from detection events and administer blocklist status.</p>
        </div>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}
      {notice && <div className="notice notice-safe">{notice}</div>}

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <RefreshCw size={17} /> Real-Time Threat Intelligence Feed Sync
          </h2>
        </div>

        <form onSubmit={handleSyncFeed} style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          <div className="toolbar" style={{ marginBottom: 0 }}>
            <select
              className="select"
              style={{ width: 170 }}
              value={feedSource}
              onChange={(e) => setFeedSource(e.target.value as "urlhaus" | "phishtank" | "custom_list")}
              aria-label="Threat intelligence source"
            >
              <option value="urlhaus">URLhaus Feed</option>
              <option value="phishtank">PhishTank Feed</option>
              <option value="custom_list">Custom Bulk Feed</option>
            </select>
            {feedSource !== "custom_list" && (
              <label style={{ display: "inline-flex", alignItems: "center", gap: 6, fontSize: "0.86rem" }}>
                <input
                  type="checkbox"
                  checked={liveFetch}
                  onChange={(e) => setLiveFetch(e.target.checked)}
                />
                Fetch from configured HTTPS feed URL
              </label>
            )}
            <button type="submit" className="btn btn-primary" disabled={syncingFeed}>
              <RefreshCw size={14} /> {syncingFeed ? "Syncing..." : "Sync Threat Feed"}
            </button>
          </div>
          <textarea
            className="textarea"
            rows={3}
            placeholder="Optional: paste URLhaus/PhishTank CSV, JSON, or newline URLs/hosts to validate & import offline..."
            value={feedText}
            onChange={(e) => setFeedText(e.target.value)}
            aria-label="Offline threat feed payload"
          />
        </form>

        {feedRuns.length > 0 && (
          <div className="table-wrap" style={{ marginTop: 12 }}>
            <table className="table">
              <thead>
                <tr>
                  <th>Source</th>
                  <th>Status</th>
                  <th>Fetched</th>
                  <th>Added</th>
                  <th>Updated</th>
                  <th>Skipped</th>
                  <th>Started</th>
                </tr>
              </thead>
              <tbody>
                {feedRuns.map((run) => (
                  <tr key={run.id}>
                    <td className="mono">{run.source}</td>
                    <td>
                      <StatusBadge status={run.status === "completed" ? "active" : run.status} />
                    </td>
                    <td className="mono">{run.fetched_count}</td>
                    <td className="mono" style={{ color: "var(--safe)" }}>{run.added_count}</td>
                    <td className="mono">{run.updated_count}</td>
                    <td className="mono">{run.skipped_count}</td>
                    <td style={{ fontSize: "0.8rem", color: "var(--text-secondary)" }}>
                      {formatDateTime(run.started_at)}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">Add Known Malicious Domain</h2>
        </div>
        <form onSubmit={handleAddThreat} className="toolbar" style={{ marginBottom: 0 }}>
          <input
            type="text"
            className="input toolbar-grow"
            placeholder="suspicious-login-verify.xyz"
            value={newHost}
            onChange={(e) => setNewHost(e.target.value)}
            aria-label="New threat host"
          />
          <select
            className="select"
            style={{ width: 160 }}
            aria-label="Threat source"
            value={newSource}
            onChange={(e) => setNewSource(e.target.value as ThreatSource)}
          >
            <option value="admin">admin</option>
            <option value="phishtank">phishtank</option>
            <option value="urlhaus">urlhaus</option>
            <option value="model_detection">model_detection</option>
          </select>
          <input
            type="number"
            min="0"
            max="1"
            step="0.01"
            className="input"
            style={{ width: 110 }}
            value={newConfidence}
            onChange={(e) => setNewConfidence(e.target.value)}
            aria-label="Confidence score"
          />
          <button type="submit" className="btn btn-primary" disabled={creating}>
            <Plus size={15} /> {creating ? "Adding..." : "Add Host"}
          </button>
        </form>
      </div>

      <div className="card">
        <form onSubmit={handleSearch} className="toolbar">
          <input
            type="text"
            className="input toolbar-grow"
            placeholder="Search host..."
            value={searchInput}
            onChange={(e) => setSearchInput(e.target.value)}
            aria-label="Search threat hosts"
          />
          <select
            className="select"
            style={{ width: 170 }}
            aria-label="Filter threat status"
            value={statusFilter}
            onChange={(e) => {
              setPage(1);
              setStatusFilter(e.target.value as ThreatStatus | "all");
            }}
          >
            <option value="active">Active</option>
            <option value="false_positive">False Positive</option>
            <option value="expired">Expired</option>
            <option value="all">All Statuses</option>
          </select>
          <button type="submit" className="btn btn-primary">
            <Search size={15} /> Search
          </button>
        </form>

        {loading ? (
          <div className="empty-state">Loading threat records...</div>
        ) : items.length === 0 ? (
          <div className="empty-state">No threat records match the current filter.</div>
        ) : (
          <>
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
                    <th>Actions</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map((item) => (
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
                      <td>
                        <div className="row-actions">
                          {item.status !== "active" && (
                            <button
                              type="button"
                              className="btn btn-sm btn-safe"
                              onClick={() => void handleStatusChange(item.host, "active")}
                            >
                              Activate
                            </button>
                          )}
                          {item.status !== "expired" && (
                            <button
                              type="button"
                              className="btn btn-sm"
                              onClick={() => void handleStatusChange(item.host, "expired")}
                            >
                              Expire
                            </button>
                          )}
                          {item.status !== "false_positive" && (
                            <button
                              type="button"
                              className="btn btn-sm"
                              onClick={() => void handleStatusChange(item.host, "false_positive")}
                            >
                              Allowlist
                            </button>
                          )}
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
