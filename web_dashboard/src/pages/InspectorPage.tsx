import React, { useState } from "react";
import { AlertOctagon, Globe, MailCheck, ShieldAlert, Volume2 } from "lucide-react";
import { api, ApiError } from "../api/client";
import { StatusBadge, VerdictBadge } from "../components/Badge";
import { useLanguage } from "../context/LanguageContext";
import type { DeepAnalyzeResponse, MessageAnalyzeResponse } from "../types/api";
import { formatRiskScore } from "../utils/format";
import { speakSecurityWarning } from "../utils/voiceAlert";

export const InspectorPage: React.FC = () => {
  const { language } = useLanguage();

  const [urlInput, setUrlInput] = useState("");
  const [liveCheck, setLiveCheck] = useState(true);
  const [deepLoading, setDeepLoading] = useState(false);
  const [deepError, setDeepError] = useState<string | null>(null);
  const [deepResult, setDeepResult] = useState<DeepAnalyzeResponse | null>(null);

  const [channel, setChannel] = useState<"sms" | "email" | "chat">("sms");
  const [msgText, setMsgText] = useState("");
  const [msgLoading, setMsgLoading] = useState(false);
  const [msgError, setMsgError] = useState<string | null>(null);
  const [msgResult, setMsgResult] = useState<MessageAnalyzeResponse | null>(null);

  const handleDeepAnalyze = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!urlInput.trim()) return;
    setDeepError(null);
    setDeepLoading(true);
    try {
      const res = await api.analyzeDeep(urlInput.trim(), liveCheck, liveCheck);
      setDeepResult(res);
      if (res.voice_alert_text) {
        speakSecurityWarning(res.voice_alert_text);
      }
    } catch (err) {
      setDeepError(err instanceof ApiError ? err.detail : "Deep analysis failed");
    } finally {
      setDeepLoading(false);
    }
  };

  const handleMessageAnalyze = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!msgText.trim()) return;
    setMsgError(null);
    setMsgLoading(true);
    try {
      const res = await api.analyzeMessage(channel, msgText.trim());
      setMsgResult(res);
      if (res.voice_alert_text) {
        speakSecurityWarning(res.voice_alert_text);
      }
    } catch (err) {
      setMsgError(err instanceof ApiError ? err.detail : "Message analysis failed");
    } finally {
      setMsgLoading(false);
    }
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1>Deep URL & Message Inspector</h1>
          <p>
            Inspect HTTPS, SSL certificates, DNS records, RDAP domain age, passive page forms (via isolated SSRF-safe worker), and SMS/Email links.
          </p>
        </div>
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <Globe size={18} style={{ color: "var(--accent)" }} />
            Deep Domain & Isolated Website Analysis
          </h2>
        </div>

        <form onSubmit={handleDeepAnalyze} style={{ display: "flex", flexDirection: "column", gap: 10 }}>
          <div className="toolbar" style={{ marginBottom: 0 }}>
            <input
              type="text"
              className="input toolbar-grow"
              placeholder="https://example.com/login"
              value={urlInput}
              onChange={(e) => setUrlInput(e.target.value)}
              aria-label="URL for deep inspection"
            />
            <button type="submit" className="btn btn-primary" disabled={deepLoading}>
              {deepLoading ? "Inspecting..." : "Run Deep Analysis"}
            </button>
          </div>
          <label style={{ display: "inline-flex", alignItems: "center", gap: 8, fontSize: "0.85rem" }}>
            <input
              type="checkbox"
              checked={liveCheck}
              onChange={(e) => setLiveCheck(e.target.checked)}
            />
            Include isolated worker live DNS / SSL / RDAP / passive HTML check (SSRF-hardened)
          </label>
        </form>

        {deepError && <div className="notice notice-danger" style={{ marginTop: 12 }}>{deepError}</div>}

        {deepResult && (
          <div style={{ marginTop: 16, display: "flex", flexDirection: "column", gap: 12 }}>
            {deepResult.emergency_alert && (
              <div className="notice notice-danger" style={{ fontWeight: 600 }}>
                <AlertOctagon size={18} style={{ flexShrink: 0 }} />
                <span>EMERGENCY SECURITY ALERT: High-confidence phishing destination detected!</span>
              </div>
            )}

            <div className="notice" style={{ justifyContent: "space-between", flexWrap: "wrap", alignItems: "center" }}>
              <div>
                <div style={{ display: "flex", alignItems: "center", gap: 10, flexWrap: "wrap" }}>
                  <VerdictBadge verdict={deepResult.verdict} />
                  <strong className="mono">{deepResult.host}</strong>
                  <span>Risk: {formatRiskScore(deepResult.risk_score)}</span>
                  <StatusBadge status={deepResult.https_submitted ? "HTTPS" : "HTTP"} />
                  {deepResult.is_duplicate && <span className="badge badge-warn">Duplicate Scan</span>}
                </div>
                <p style={{ margin: "6px 0 4px" }}>{deepResult.safety_explanation}</p>
                <p style={{ margin: 0, fontSize: "0.82rem", color: "var(--text-secondary)" }}>
                  {deepResult.multilingual_summary[language] || deepResult.multilingual_summary.en}
                </p>
              </div>
              {deepResult.voice_alert_text && (
                <button
                  type="button"
                  className="btn btn-sm"
                  onClick={() => speakSecurityWarning(deepResult.voice_alert_text, true)}
                >
                  <Volume2 size={14} /> Voice Alert
                </button>
              )}
            </div>

            <div className="grid-3">
              <div className="card" style={{ padding: 12 }}>
                <strong style={{ fontSize: "0.86rem" }}>Reputation & URL Cues</strong>
                <ul style={{ margin: "8px 0 0", paddingLeft: 18, fontSize: "0.82rem", color: "var(--text-secondary)" }}>
                  <li>Tranco Allowlist: {deepResult.reputation.in_allowlist ? "Yes" : "No"}</li>
                  <li>Blocklist Match: {deepResult.blocklist_match.matched ? "Matched" : "Clean"}</li>
                  <li>Raw IP Host: {deepResult.url_signals.has_ip_host ? "Yes" : "No"}</li>
                  <li>Punycode (xn--): {deepResult.url_signals.punycode_homograph ? "Yes" : "No"}</li>
                  <li>URL Entropy: {String(deepResult.url_signals.entropy_url)}</li>
                </ul>
              </div>

              <div className="card" style={{ padding: 12 }}>
                <strong style={{ fontSize: "0.86rem" }}>
                  DNS, SSL & Domain Age ({deepResult.live_inspection_status})
                </strong>
                <ul style={{ margin: "8px 0 0", paddingLeft: 18, fontSize: "0.82rem", color: "var(--text-secondary)" }}>
                  <li>
                    SSL Verified:{" "}
                    {deepResult.ssl ? (deepResult.ssl.verified ? "Yes" : String(deepResult.ssl.error || "No")) : "Not checked"}
                  </li>
                  <li>SSL Issuer: {String(deepResult.ssl?.issuer || "—")}</li>
                  <li>
                    Domain Age:{" "}
                    {deepResult.domain_age?.age_days != null
                      ? `${deepResult.domain_age.age_days} days`
                      : String(deepResult.domain_age?.status || "Not checked")}
                  </li>
                  <li>
                    DNS A Records:{" "}
                    {Array.isArray(deepResult.dns?.a_records)
                      ? deepResult.dns.a_records.slice(0, 2).join(", ") || "None"
                      : "—"}
                  </li>
                </ul>
              </div>

              <div className="card" style={{ padding: 12 }}>
                <strong style={{ fontSize: "0.86rem" }}>Passive Website Indicators</strong>
                {deepResult.page_analysis ? (
                  <ul style={{ margin: "8px 0 0", paddingLeft: 18, fontSize: "0.82rem", color: "var(--text-secondary)" }}>
                    <li>Title: {String(deepResult.page_analysis.page_title || "—")}</li>
                    <li>Password Inputs: {String(deepResult.page_analysis.password_inputs ?? 0)}</li>
                    <li>Hidden Iframes: {String(deepResult.page_analysis.hidden_iframes ?? 0)}</li>
                    <li>
                      Fake Login Likelihood: {String(deepResult.page_analysis.fake_login_likelihood ?? 0)}%
                    </li>
                  </ul>
                ) : (
                  <p style={{ margin: "8px 0 0", fontSize: "0.82rem", color: "var(--text-muted)" }}>
                    Live worker not active or skipped. Static URL & blocklist analysis completed safely.
                  </p>
                )}
              </div>
            </div>
          </div>
        )}
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <MailCheck size={18} style={{ color: "var(--cyan)" }} />
            Email & SMS Link Checker
          </h2>
        </div>

        <form onSubmit={handleMessageAnalyze} style={{ display: "flex", flexDirection: "column", gap: 12 }}>
          <div className="toolbar" style={{ marginBottom: 0 }}>
            <select
              className="select"
              style={{ width: 160 }}
              value={channel}
              onChange={(e) => setChannel(e.target.value as "sms" | "email" | "chat")}
              aria-label="Message channel"
            >
              <option value="sms">SMS Message</option>
              <option value="email">Email Body</option>
              <option value="chat">Chat / WhatsApp</option>
            </select>
            <span style={{ fontSize: "0.82rem", color: "var(--text-secondary)" }}>
              Paste suspicious SMS or email text explicitly to extract and scan links safely.
            </span>
          </div>

          <textarea
            className="textarea"
            rows={4}
            placeholder="Example: URGENT your KYC is suspended! Verify OTP at http://hdfc-kyc-verify.xyz"
            value={msgText}
            onChange={(e) => setMsgText(e.target.value)}
            aria-label="Message content"
          />

          <div>
            <button type="submit" className="btn btn-primary" disabled={msgLoading}>
              {msgLoading ? "Scanning message..." : "Scan Message Links"}
            </button>
          </div>
        </form>

        {msgError && <div className="notice notice-danger" style={{ marginTop: 12 }}>{msgError}</div>}

        {msgResult && (
          <div style={{ marginTop: 16, display: "flex", flexDirection: "column", gap: 12 }}>
            {msgResult.emergency_alert && (
              <div className="notice notice-danger" style={{ fontWeight: 600 }}>
                <ShieldAlert size={18} />
                <span>EMERGENCY: Phishing link detected inside {msgResult.channel.toUpperCase()} message!</span>
              </div>
            )}

            <div className="notice" style={{ justifyContent: "space-between", flexWrap: "wrap", alignItems: "center" }}>
              <div>
                <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                  <VerdictBadge verdict={msgResult.overall_verdict} />
                  <strong>Extracted {msgResult.extracted_urls_count} link(s)</strong>
                </div>
                <p style={{ margin: "6px 0 4px" }}>{msgResult.safety_explanation}</p>
                <p style={{ margin: 0, fontSize: "0.82rem", color: "var(--text-secondary)" }}>
                  {msgResult.multilingual_summary[language] || msgResult.multilingual_summary.en}
                </p>
              </div>
              {msgResult.voice_alert_text && (
                <button
                  type="button"
                  className="btn btn-sm"
                  onClick={() => speakSecurityWarning(msgResult.voice_alert_text, true)}
                >
                  <Volume2 size={14} /> Voice Alert
                </button>
              )}
            </div>

            {msgResult.social_engineering_cues.length > 0 && (
              <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
                {msgResult.social_engineering_cues.map((cue, idx) => (
                  <span key={idx} className="badge badge-warn">
                    {cue}
                  </span>
                ))}
              </div>
            )}

            {msgResult.links.length > 0 && (
              <div className="table-wrap">
                <table className="table">
                  <thead>
                    <tr>
                      <th>Extracted URL</th>
                      <th>Host</th>
                      <th>Verdict</th>
                      <th>Risk Score</th>
                      <th>Reason</th>
                    </tr>
                  </thead>
                  <tbody>
                    {msgResult.links.map((link, idx) => (
                      <tr key={`${link.url}-${idx}`}>
                        <td className="mono truncate-url">{link.url}</td>
                        <td className="mono">{link.host || "—"}</td>
                        <td>
                          {link.verdict ? <VerdictBadge verdict={link.verdict} /> : <span className="badge badge-danger">Invalid</span>}
                        </td>
                        <td className="mono">{formatRiskScore(link.risk_score)}</td>
                        <td style={{ fontSize: "0.82rem", color: "var(--text-secondary)" }}>
                          {link.error || link.reason} {link.is_duplicate ? "(Duplicate)" : ""}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        )}
      </div>
    </>
  );
};
