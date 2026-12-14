import React, { useCallback, useEffect, useState } from "react";
import { ArrowUpCircle, CheckCircle2, Cpu, Info, RotateCcw } from "lucide-react";
import { api, ApiError } from "../../api/client";
import { StatusBadge } from "../../components/Badge";
import type { ModelCandidateItem, ModelVersionItem } from "../../types/api";
import { formatDateTime, formatPercent } from "../../utils/format";

export const AdminModelsPage: React.FC = () => {
  const [versions, setVersions] = useState<ModelVersionItem[]>([]);
  const [candidates, setCandidates] = useState<ModelCandidateItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const [versionLabel, setVersionLabel] = useState("");
  const [notes, setNotes] = useState("");
  const [registering, setRegistering] = useState(false);

  const [datasetRelPath, setDatasetRelPath] = useState("cleaned/urls_clean.csv");
  const [evaluating, setEvaluating] = useState(false);
  const [actingId, setActingId] = useState<string | null>(null);

  const loadModels = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [vers, cands] = await Promise.all([
        api.listModelVersions(),
        api.listModelCandidates(1, 10),
      ]);
      setVersions(vers);
      setCandidates(cands.items);
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to load model versions");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadModels();
  }, [loadModels]);

  const handleRegisterCurrent = async (e: React.FormEvent) => {
    e.preventDefault();
    setRegistering(true);
    setError(null);
    setNotice(null);
    try {
      const reg = await api.registerCurrentModel({
        version: versionLabel.trim() || undefined,
        activate: true,
        notes: notes.trim() || undefined,
      });
      setVersionLabel("");
      setNotes("");
      setNotice(`Registered serving model as ${reg.version}`);
      void loadModels();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to register model version");
    } finally {
      setRegistering(false);
    }
  };

  const handleEvaluateCandidate = async (e: React.FormEvent) => {
    e.preventDefault();
    setEvaluating(true);
    setError(null);
    setNotice(null);
    try {
      const cand = await api.evaluateCandidateModel({
        dataset_relative_path: datasetRelPath.trim() || "cleaned/urls_clean.csv",
        max_rows: 4000,
      });
      setNotice(
        `Evaluated ${cand.candidate_id}: ${cand.passed_gate ? "PASSED gate" : "FAILED gate"} (${cand.gate_reason})`
      );
      void loadModels();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Candidate evaluation failed");
    } finally {
      setEvaluating(false);
    }
  };

  const handlePromote = async (cand: ModelCandidateItem) => {
    setActingId(cand.candidate_id);
    setError(null);
    setNotice(null);
    try {
      const res = await api.promoteCandidate(cand.candidate_id, {
        force: false,
        notes: `Promoted via Admin Panel (prev backup: ${cand.candidate_id})`,
      });
      setNotice(
        `Promoted ${res.promoted_version.version}. Previous production model backed up as ${res.backup_version}.`
      );
      void loadModels();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Promotion blocked");
    } finally {
      setActingId(null);
    }
  };

  const handleRollback = async (version: string) => {
    setActingId(version);
    setError(null);
    setNotice(null);
    try {
      const restored = await api.rollbackModelVersion(version);
      setNotice(`Rolled back production model to ${restored.version}`);
      void loadModels();
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Rollback failed");
    } finally {
      setActingId(null);
    }
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1>Model Version Management</h1>
          <p>Inspect production serving artifacts, evaluation metrics, thresholds, and SHA-256 checksums.</p>
        </div>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}
      {notice && <div className="notice notice-safe">{notice}</div>}

      <div className="notice">
        <Info size={16} style={{ flexShrink: 0, marginTop: 2 }} />
        <span>
          Production release policy: models are never swapped automatically without offline evaluation
          and explicit registration. Registering records the currently serving artifact SHA-256 for rollback tracking.
        </span>
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <ArrowUpCircle size={18} /> Controlled Candidate Training & Gate Evaluation
          </h2>
        </div>

        <form onSubmit={handleEvaluateCandidate} className="toolbar" style={{ marginBottom: 0 }}>
          <input
            type="text"
            className="input toolbar-grow"
            placeholder="Dataset CSV relative to ml/data/ (e.g. cleaned/urls_clean.csv)"
            value={datasetRelPath}
            onChange={(e) => setDatasetRelPath(e.target.value)}
            aria-label="Candidate dataset path"
          />
          <button type="submit" className="btn btn-primary" disabled={evaluating}>
            {evaluating ? "Validating & Training..." : "Evaluate Candidate Model"}
          </button>
        </form>

        {candidates.length > 0 && (
          <div className="table-wrap" style={{ marginTop: 14 }}>
            <table className="table">
              <thead>
                <tr>
                  <th>Candidate ID</th>
                  <th>Dataset</th>
                  <th>Candidate F1 / AUC</th>
                  <th>Prod F1 / AUC</th>
                  <th>Gate</th>
                  <th>Status</th>
                  <th>Action</th>
                </tr>
              </thead>
              <tbody>
                {candidates.map((c) => (
                  <tr key={c.candidate_id}>
                    <td className="mono">{c.candidate_id}</td>
                    <td className="mono">{c.dataset_source}</td>
                    <td className="mono">
                      {formatPercent(c.candidate_metrics.f1)} / {formatPercent(c.candidate_metrics.roc_auc)}
                    </td>
                    <td className="mono">
                      {formatPercent(c.prod_metrics.f1)} / {formatPercent(c.prod_metrics.roc_auc)}
                    </td>
                    <td>
                      <StatusBadge status={c.passed_gate ? "approved" : "rejected"} />
                      <div style={{ fontSize: "0.75rem", color: "var(--text-muted)", marginTop: 3 }}>
                        {c.gate_reason}
                      </div>
                    </td>
                    <td>
                      <StatusBadge status={c.status} />
                    </td>
                    <td>
                      {c.status !== "promoted" && c.passed_gate && (
                        <button
                          type="button"
                          className="btn btn-sm btn-safe"
                          disabled={actingId === c.candidate_id}
                          onClick={() => void handlePromote(c)}
                        >
                          Approve & Promote
                        </button>
                      )}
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
          <h2 className="card-title">
            <Cpu size={18} /> Record Currently Serving Artifact
          </h2>
        </div>

        <form onSubmit={handleRegisterCurrent} className="toolbar" style={{ marginBottom: 0 }}>
          <input
            type="text"
            className="input"
            style={{ width: 200 }}
            maxLength={30}
            placeholder="Optional label (e.g. v1-prod)"
            value={versionLabel}
            onChange={(e) => setVersionLabel(e.target.value)}
            aria-label="Version label"
          />
          <input
            type="text"
            className="input toolbar-grow"
            maxLength={255}
            placeholder="Release notes (e.g. Threshold 0.78, domain-split validated)"
            value={notes}
            onChange={(e) => setNotes(e.target.value)}
            aria-label="Release notes"
          />
          <button type="submit" className="btn btn-primary" disabled={registering}>
            <CheckCircle2 size={15} /> {registering ? "Recording..." : "Register Serving Model"}
          </button>
        </form>
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">Registered Model History</h2>
        </div>

        {loading ? (
          <div className="empty-state">Loading model versions...</div>
        ) : versions.length === 0 ? (
          <div className="empty-state">No model records found.</div>
        ) : (
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th>Version</th>
                  <th>Model</th>
                  <th>Status</th>
                  <th>Threshold</th>
                  <th>Train Rows</th>
                  <th>Accuracy</th>
                  <th>Precision</th>
                  <th>Recall</th>
                  <th>F1</th>
                  <th>ROC-AUC</th>
                  <th>SHA-256</th>
                  <th>Recorded</th>
                  <th>Rollback</th>
                </tr>
              </thead>
              <tbody>
                {versions.map((v) => (
                  <tr key={`${v.version}-${v.artifact_sha256}`}>
                    <td className="mono">
                      <strong>{v.version}</strong>
                      {v.notes && (
                        <div style={{ fontSize: "0.75rem", color: "var(--text-muted)", fontFamily: "inherit" }}>
                          {v.notes}
                        </div>
                      )}
                    </td>
                    <td>{v.model_name}</td>
                    <td>
                      <div className="row-actions">
                        {v.is_serving && <StatusBadge status="serving" />}
                        {v.is_active && <StatusBadge status="active" />}
                        {!v.is_serving && !v.is_active && <StatusBadge status="archived" />}
                      </div>
                    </td>
                    <td className="mono">{v.threshold.toFixed(2)}</td>
                    <td className="mono">{v.train_rows?.toLocaleString() ?? "—"}</td>
                    <td className="mono">{formatPercent(v.test_metrics.accuracy)}</td>
                    <td className="mono">{formatPercent(v.test_metrics.precision)}</td>
                    <td className="mono">{formatPercent(v.test_metrics.recall)}</td>
                    <td className="mono">{formatPercent(v.test_metrics.f1)}</td>
                    <td className="mono">{formatPercent(v.test_metrics.roc_auc)}</td>
                    <td className="mono" title={v.artifact_sha256 || ""}>
                      {v.artifact_sha256 ? `${v.artifact_sha256.slice(0, 12)}…` : "—"}
                    </td>
                    <td style={{ fontSize: "0.8rem", color: "var(--text-secondary)" }}>
                      {formatDateTime(v.created_at)}
                    </td>
                    <td>
                      {!v.is_serving && v.version !== "unregistered" && (
                        <button
                          type="button"
                          className="btn btn-sm"
                          disabled={actingId === v.version}
                          onClick={() => void handleRollback(v.version)}
                        >
                          <RotateCcw size={13} /> Rollback
                        </button>
                      )}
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
