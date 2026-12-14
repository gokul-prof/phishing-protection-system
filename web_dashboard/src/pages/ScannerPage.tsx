import React, { useState } from "react";
import { Download, Search } from "lucide-react";
import { api, ApiError } from "../api/client";
import { VerdictBadge } from "../components/Badge";
import { useLanguage } from "../context/LanguageContext";
import type { BatchItem, DetectResponse } from "../types/api";
import { formatRiskScore } from "../utils/format";

export const ScannerPage: React.FC = () => {
  const { t } = useLanguage();

  const [singleUrl, setSingleUrl] = useState("");
  const [singleLoading, setSingleLoading] = useState(false);
  const [singleResult, setSingleResult] = useState<DetectResponse | null>(null);
  const [singleError, setSingleError] = useState<string | null>(null);

  const [batchText, setBatchText] = useState("");
  const [batchLoading, setBatchLoading] = useState(false);
  const [batchResults, setBatchResults] = useState<BatchItem[]>([]);
  const [batchError, setBatchError] = useState<string | null>(null);

  const handleSingleCheck = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!singleUrl.trim()) return;
    setSingleError(null);
    setSingleLoading(true);
    try {
      setSingleResult(await api.detectUrl(singleUrl.trim()));
    } catch (err) {
      setSingleError(err instanceof ApiError ? err.detail : "URL analysis failed");
    } finally {
      setSingleLoading(false);
    }
  };

  const handleBatchCheck = async (e: React.FormEvent) => {
    e.preventDefault();
    const urls = batchText
      .split(/\r?\n/)
      .map((s) => s.trim())
      .filter(Boolean);
    if (urls.length === 0) return;
    if (urls.length > 20) {
      setBatchError("Batch scan accepts up to 20 URLs per request.");
      return;
    }

    setBatchError(null);
    setBatchLoading(true);
    try {
      const res = await api.detectBatch(urls);
      setBatchResults(res.results);
    } catch (err) {
      setBatchError(err instanceof ApiError ? err.detail : "Batch analysis failed");
    } finally {
      setBatchLoading(false);
    }
  };

  const handlePdf = async (scanId: string) => {
    const blob = await api.downloadPdfReport(scanId);
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `scan-report-${scanId.slice(0, 8)}.pdf`;
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1>{t.navScanner}</h1>
          <p>{t.mlScoreDisclaimer}</p>
        </div>
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <Search size={18} /> Single URL Analysis
          </h2>
        </div>

        <form onSubmit={handleSingleCheck} className="toolbar">
          <input
            type="text"
            className="input toolbar-grow"
            placeholder="https://example.com/verify-account"
            value={singleUrl}
            onChange={(e) => setSingleUrl(e.target.value)}
            aria-label="Single URL input"
          />
          <button type="submit" className="btn btn-primary" disabled={singleLoading}>
            {singleLoading ? t.checking : t.checkUrlButton}
          </button>
        </form>

        {singleError && <div className="notice notice-danger">{singleError}</div>}

        {singleResult && (
          <div
            className={`notice ${
              singleResult.verdict === "phishing"
                ? "notice-danger"
                : singleResult.verdict === "suspicious"
                  ? "notice-warn"
                  : "notice-safe"
            }`}
            style={{ justifyContent: "space-between", alignItems: "center", flexWrap: "wrap" }}
          >
            <div>
              <div style={{ display: "flex", alignItems: "center", gap: 10, flexWrap: "wrap" }}>
                <VerdictBadge verdict={singleResult.verdict} />
                <strong className="mono">{singleResult.host}</strong>
                <span>Risk: {formatRiskScore(singleResult.risk_score)}</span>
                {singleResult.is_duplicate && (
                  <span className="badge badge-warn">Duplicate URL</span>
                )}
              </div>
              <p style={{ margin: "6px 0 0", fontSize: "0.84rem" }}>
                {singleResult.reason} · Model: {singleResult.model_name}
              </p>
            </div>
            {singleResult.scan_id && (
              <button
                type="button"
                className="btn btn-sm"
                onClick={() => void handlePdf(singleResult.scan_id!)}
              >
                <Download size={14} /> PDF Report
              </button>
            )}
          </div>
        )}
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">Batch URL Scanner (up to 20 URLs)</h2>
        </div>

        <form onSubmit={handleBatchCheck} style={{ display: "flex", flexDirection: "column", gap: 12 }}>
          <textarea
            className="textarea"
            rows={5}
            placeholder={"https://www.wikipedia.org\nhttp://paypal-secure-login.verify-account-update.xyz"}
            value={batchText}
            onChange={(e) => setBatchText(e.target.value)}
            aria-label="Batch URLs input"
          />
          <div>
            <button type="submit" className="btn btn-primary" disabled={batchLoading}>
              {batchLoading ? t.checking : "Analyze Batch"}
            </button>
          </div>
        </form>

        {batchError && (
          <div className="notice notice-danger" style={{ marginTop: 12 }}>
            {batchError}
          </div>
        )}

        {batchResults.length > 0 && (
          <div className="table-wrap" style={{ marginTop: 16 }}>
            <table className="table">
              <thead>
                <tr>
                  <th>URL</th>
                  <th>Verdict</th>
                  <th>Risk Score</th>
                  <th>Reason</th>
                  <th>Report</th>
                </tr>
              </thead>
              <tbody>
                {batchResults.map((item, idx) => (
                  <tr key={`${item.url}-${idx}`}>
                    <td>
                      <span className="truncate-url mono" title={item.url}>
                        {item.url}
                      </span>
                    </td>
                    <td>
                      {item.result ? (
                        <VerdictBadge verdict={item.result.verdict} />
                      ) : (
                        <span className="badge badge-danger">Error</span>
                      )}
                    </td>
                    <td className="mono">
                      {item.result ? formatRiskScore(item.result.risk_score) : "—"}
                    </td>
                    <td style={{ color: "var(--text-secondary)", fontSize: "0.82rem" }}>
                      {item.result ? item.result.reason : item.error}
                    </td>
                    <td>
                      {item.result?.scan_id && (
                        <button
                          type="button"
                          className="btn btn-sm"
                          onClick={() => void handlePdf(item.result!.scan_id!)}
                        >
                          <Download size={13} /> PDF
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
