import React, { useEffect, useState } from "react";
import { Shield, User as UserIcon } from "lucide-react";
import { api, ApiError } from "../api/client";
import { useAuth } from "../context/AuthContext";
import { useLanguage } from "../context/LanguageContext";
import { useTheme } from "../context/ThemeContext";
import type { Language } from "../i18n/translations";
import type { ProtectionStatus } from "../types/api";
import { formatDateTime } from "../utils/format";
import { isVoiceAlertsEnabled, setVoiceAlertsEnabled, speakSecurityWarning } from "../utils/voiceAlert";

export const SettingsPage: React.FC = () => {
  const { user } = useAuth();
  const { theme, setTheme } = useTheme();
  const { language, setLanguage, t } = useLanguage();

  const [protection, setProtection] = useState<ProtectionStatus | null>(null);
  const [voiceEnabled, setVoiceEnabled] = useState<boolean>(() => isVoiceAlertsEnabled());
  const [error, setError] = useState<string | null>(null);
  const [savedMsg, setSavedMsg] = useState<string | null>(null);

  useEffect(() => {
    void api
      .getProtectionStatus()
      .then(setProtection)
      .catch((err) => setError(err instanceof ApiError ? err.detail : "Failed to load settings"));
  }, []);

  const toggleEnabled = async () => {
    if (!protection) return;
    setError(null);
    try {
      const next = protection.enabled
        ? await api.disableProtection()
        : await api.enableProtection();
      setProtection(next);
      setSavedMsg("Protection preference updated.");
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to update protection");
    }
  };

  const updatePref = async (key: "block_phishing" | "notify_suspicious", val: boolean) => {
    setError(null);
    try {
      const next = await api.updateProtectionPreferences({ [key]: val });
      setProtection(next);
      setSavedMsg("Preferences saved.");
    } catch (err) {
      setError(err instanceof ApiError ? err.detail : "Failed to update preferences");
    }
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1>{t.navSettings}</h1>
          <p>Manage account preferences, display theme, language, and protection behavior.</p>
        </div>
      </div>

      {error && <div className="notice notice-danger">{error}</div>}
      {savedMsg && <div className="notice notice-safe">{savedMsg}</div>}

      <div className="grid-2">
        <div className="card">
          <div className="card-header">
            <h2 className="card-title">
              <UserIcon size={18} /> Account Profile
            </h2>
          </div>
          {user && (
            <div style={{ display: "flex", flexDirection: "column", gap: 10, fontSize: "0.9rem" }}>
              <div>
                <span style={{ color: "var(--text-muted)" }}>Name: </span>
                <strong>{user.full_name}</strong>
              </div>
              <div>
                <span style={{ color: "var(--text-muted)" }}>Email: </span>
                <span className="mono">{user.email}</span>
              </div>
              <div>
                <span style={{ color: "var(--text-muted)" }}>Role: </span>
                <span className="badge badge-accent">{user.role}</span>
              </div>
              <div>
                <span style={{ color: "var(--text-muted)" }}>Joined: </span>
                {formatDateTime(user.created_at)}
              </div>
            </div>
          )}
        </div>

        <div className="card">
          <div className="card-header">
            <h2 className="card-title">Appearance & Language</h2>
          </div>

          <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
            <div className="form-field">
              <label htmlFor="pref-theme">Theme Mode</label>
              <select
                id="pref-theme"
                className="select"
                value={theme}
                onChange={(e) => setTheme(e.target.value as "dark" | "light")}
              >
                <option value="dark">Dark Cybersecurity Mode</option>
                <option value="light">Light High-Contrast Mode</option>
              </select>
            </div>

            <div className="form-field">
              <label htmlFor="pref-lang">Interface Language</label>
              <select
                id="pref-lang"
                className="select"
                value={language}
                onChange={(e) => setLanguage(e.target.value as Language)}
              >
                <option value="en">English</option>
                <option value="ta">தமிழ் (Tamil)</option>
                <option value="tanglish">Tanglish</option>
              </select>
            </div>

            <label style={{ display: "flex", alignItems: "center", gap: 8, fontSize: "0.88rem" }}>
              <input
                type="checkbox"
                checked={voiceEnabled}
                onChange={(e) => {
                  const next = e.target.checked;
                  setVoiceEnabled(next);
                  setVoiceAlertsEnabled(next);
                  if (next) {
                    speakSecurityWarning("Voice security alerts enabled.", true);
                  }
                }}
              />
              Enable spoken browser Voice Alerts for phishing detections
            </label>
          </div>
        </div>
      </div>

      <div className="card">
        <div className="card-header">
          <h2 className="card-title">
            <Shield size={18} /> Background Protection Sync Preferences
          </h2>
        </div>

        {protection && (
          <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
            <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", flexWrap: "wrap", gap: 10 }}>
              <div>
                <strong>Master Protection Sync</strong>
                <div style={{ fontSize: "0.84rem", color: "var(--text-secondary)" }}>
                  {protection.note}
                </div>
              </div>
              <button
                type="button"
                className={`btn ${protection.enabled ? "btn-danger" : "btn-safe"}`}
                onClick={() => void toggleEnabled()}
              >
                {protection.enabled ? t.disableProtection : t.enableProtection}
              </button>
            </div>

            <label style={{ display: "flex", alignItems: "center", gap: 8 }}>
              <input
                type="checkbox"
                checked={protection.block_phishing}
                onChange={(e) => void updatePref("block_phishing", e.target.checked)}
              />
              Block known phishing hosts across connected mobile/browser apps
            </label>

            <label style={{ display: "flex", alignItems: "center", gap: 8 }}>
              <input
                type="checkbox"
                checked={protection.notify_suspicious}
                onChange={(e) => void updatePref("notify_suspicious", e.target.checked)}
              />
              Alert on suspicious URLs or unrecognized domain patterns
            </label>
          </div>
        )}
      </div>
    </>
  );
};
