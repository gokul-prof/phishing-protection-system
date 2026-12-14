import React, { useEffect, useState } from "react";
import { Database } from "lucide-react";
import { api, ApiError } from "../../api/client";
import { StatusBadge } from "../../components/Badge";
import { BenchmarkBarChart } from "../../components/Charts";
import type { ChartInfo, DatasetOverview } from "../../types/api";
import { formatBytes, formatPercent } from "../../utils/format";

type MetricKey = "f1" | "roc_auc" | "accuracy" | "precision" | "recall" | "fpr";

const AuthenticatedChartImage: React.FC<{ chart: ChartInfo }> = ({ chart }) => {
  const [src, setSrc] = useState<string | null>(null);

  useEffect(() => {
    let active = true;
    let objectUrl: string | null = null;
    void api
      .fetchAdminChart(chart.category, chart.filename)
      .then((blob) => {
        if (!active) return;
        objectUrl = URL.createObjectURL(blob);
        setSrc(objectUrl);
      })
      .catch(() => {
        if (active) setSrc(null);
      });
    return () => {
      active = false;
      if (objectUrl) URL.revokeObjectURL(objectUrl);
    };
  }, [chart.category, chart.filename]);

  return (
    <div className="chart-thumb">
      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", gap: 6 }}>
        <strong style={{ fontSize: "0.84rem" }}>{chart.title}</strong>
        <StatusBadge status={chart.category} />
      </div>
      {src ? (
        <img src={src} alt={chart.title} loading="lazy" />
      ) : (
        <div
          style={{
            height: 170,
            display: "grid",
            placeItems: "center",
            color: "var(--text-muted)",
            fontSize: "0.8rem",
          }}
        >
          Loading chart...
        </div>
      )}
    </div>
  );
};

export const AdminDatasetsPage: React.FC = () => {
  const [data, setData] = useState<DatasetOverview | null>(null);
  const [metric, setMetric] = useState<MetricKey>("f1");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    void api
      .getAdminDatasets()
      .then(setData)
      .catch((err) => setError(err instanceof ApiError ? err.detail : "Failed to load dataset inventory"))
      .finally(() => setLoading(false));
  }, []);

  if (loading) {
    return <div className="card">Loading datasets and benchmark artifacts...</div>;
  }

  return (
    <>
      <div className="page-header">
        <div>
          <h1>Dataset & EDA Management</h1>
          <p>Real dataset artifacts, domain-aware train/test splits, source counts, and offline evaluation figures.</p>
        </div>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}

      {data && !data.available && (
        <div className="notice notice-warn">
          ML dataset files were not found on the API host filesystem. Mount or run Phase 2/3 pipelines to populate local statistics.
        </div>
      )}

      {data && (
        <>
          <div className="grid-kpi">
            <div className="card kpi-card">
              <div className="kpi-top">
                <span>Engineered URL Features</span>
                <Database size={16} />
              </div>
              <div className="kpi-value">{data.feature_count}</div>
              <div className="kpi-sub">URL-string only (no remote fetch)</div>
            </div>
            <div className="card kpi-card">
              <div className="kpi-top">
                <span>Train Split Rows</span>
              </div>
              <div className="kpi-value">
                {data.files.find((f) => f.stage === "train_split")?.rows?.toLocaleString() ?? "—"}
              </div>
              <div className="kpi-sub">GroupShuffleSplit 80% domain-disjoint</div>
            </div>
            <div className="card kpi-card">
              <div className="kpi-top">
                <span>Test Split Rows</span>
              </div>
              <div className="kpi-value">
                {data.files.find((f) => f.stage === "test_split")?.rows?.toLocaleString() ?? "—"}
              </div>
              <div className="kpi-sub">GroupShuffleSplit 20% unseen domains</div>
            </div>
            <div className="card kpi-card">
              <div className="kpi-top">
                <span>Data Sources</span>
              </div>
              <div className="kpi-value">{Object.keys(data.sources).length}</div>
              <div className="kpi-sub">PhishTank · Tranco · Kaggle filtered</div>
            </div>
          </div>

          <div className="grid-2">
            <div className="card">
              <div className="card-header">
                <h2 className="card-title">Cleaned Dataset Sources & Path Balance</h2>
              </div>
              <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
                {Object.entries(data.sources).map(([src, count]) => (
                  <div
                    key={src}
                    style={{
                      display: "flex",
                      justifyContent: "space-between",
                      padding: "8px 10px",
                      borderRadius: 8,
                      background: "var(--bg-surface-elevated)",
                    }}
                  >
                    <span className="mono">{src}</span>
                    <strong className="mono">{count.toLocaleString()}</strong>
                  </div>
                ))}
                {Object.keys(data.path_balance).length > 0 && (
                  <div style={{ fontSize: "0.84rem", color: "var(--text-secondary)", marginTop: 6 }}>
                    Path distribution: {data.path_balance.with_path?.toLocaleString() ?? 0} with path ·{" "}
                    {data.path_balance.without_path?.toLocaleString() ?? 0} host-only
                  </div>
                )}
              </div>
            </div>

            <div className="card">
              <div className="card-header">
                <h2 className="card-title">Test Benchmark Comparison</h2>
                <select
                  className="select"
                  style={{ width: 150, padding: "5px 9px", fontSize: "0.82rem" }}
                  aria-label="Select benchmark metric"
                  value={metric}
                  onChange={(e) => setMetric(e.target.value as MetricKey)}
                >
                  <option value="f1">F1 Score</option>
                  <option value="roc_auc">ROC-AUC</option>
                  <option value="accuracy">Accuracy</option>
                  <option value="precision">Precision</option>
                  <option value="recall">Recall</option>
                  <option value="fpr">False Positive Rate</option>
                </select>
              </div>
              <BenchmarkBarChart rows={data.test_benchmarks} metric={metric} />
            </div>
          </div>

          <div className="card">
            <div className="card-header">
              <h2 className="card-title">Dataset & Feature Pipeline Files</h2>
            </div>
            <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>File</th>
                    <th>Stage</th>
                    <th>Size</th>
                    <th>Total Rows</th>
                    <th>Legitimate</th>
                    <th>Phishing</th>
                  </tr>
                </thead>
                <tbody>
                  {data.files.map((f) => (
                    <tr key={`${f.stage}-${f.name}`}>
                      <td className="mono">{f.name}</td>
                      <td>
                        <StatusBadge status={f.stage} />
                      </td>
                      <td className="mono">{formatBytes(f.size_bytes)}</td>
                      <td className="mono">{f.rows !== null ? f.rows.toLocaleString() : "—"}</td>
                      <td className="mono" style={{ color: "var(--safe)" }}>
                        {f.legitimate_rows !== null ? f.legitimate_rows.toLocaleString() : "—"}
                      </td>
                      <td className="mono" style={{ color: "var(--danger)" }}>
                        {f.phishing_rows !== null ? f.phishing_rows.toLocaleString() : "—"}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>

          {data.cv_benchmarks.length > 0 && (
            <div className="card">
              <div className="card-header">
                <h2 className="card-title">5-Fold GroupKFold CV Results</h2>
              </div>
              <div className="table-wrap">
                <table className="table">
                  <thead>
                    <tr>
                      <th>Model</th>
                      <th>Accuracy</th>
                      <th>Precision</th>
                      <th>Recall</th>
                      <th>F1</th>
                      <th>ROC-AUC</th>
                      <th>FPR</th>
                    </tr>
                  </thead>
                  <tbody>
                    {data.cv_benchmarks.map((row) => (
                      <tr key={row.model}>
                        <td>
                          <strong>{row.model}</strong>
                        </td>
                        <td className="mono">{formatPercent(row.accuracy)}</td>
                        <td className="mono">{formatPercent(row.precision)}</td>
                        <td className="mono">{formatPercent(row.recall)}</td>
                        <td className="mono">{formatPercent(row.f1)}</td>
                        <td className="mono">{formatPercent(row.roc_auc)}</td>
                        <td className="mono">{formatPercent(row.fpr)}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}

          {data.charts.length > 0 && (
            <div className="card">
              <div className="card-header">
                <h2 className="card-title">Generated EDA & Model Evaluation Figures</h2>
              </div>
              <div className="chart-gallery">
                {data.charts.map((chart) => (
                  <AuthenticatedChartImage key={`${chart.category}-${chart.filename}`} chart={chart} />
                ))}
              </div>
            </div>
          )}

          {data.notes_markdown && (
            <div className="card">
              <div className="card-header">
                <h2 className="card-title">Dataset Documentation & Limitations</h2>
              </div>
              <pre
                style={{
                  margin: 0,
                  whiteSpace: "pre-wrap",
                  fontSize: "0.84rem",
                  color: "var(--text-secondary)",
                  fontFamily: "inherit",
                }}
              >
                {data.notes_markdown}
              </pre>
            </div>
          )}
        </>
      )}
    </>
  );
};
