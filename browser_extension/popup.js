const enabledToggle = document.getElementById("enabled-toggle");
const autoWatchToggle = document.getElementById("auto-watch-toggle");
const statusLabel = document.getElementById("status-label");
const tabHostEl = document.getElementById("tab-host");
const tabVerdictEl = document.getElementById("tab-verdict");
const watchedCountEl = document.getElementById("watched-count");
const blockedCountEl = document.getElementById("blocked-count");
const rulesCountEl = document.getElementById("rules-count");
const authBox = document.getElementById("auth-box");
const connectedBox = document.getElementById("connected-box");
const syncStatusEl = document.getElementById("sync-status");
const msgBox = document.getElementById("msg-box");
const recentCard = document.getElementById("recent-card");
const recentList = document.getElementById("recent-list");

let currentTabUrl = "";

function renderRecentScans(scans) {
  recentList.textContent = "";
  const items = Array.isArray(scans) ? scans.slice(0, 4) : [];
  if (items.length === 0) {
    recentCard.style.display = "none";
    return;
  }
  recentCard.style.display = "flex";
  for (const item of items) {
    const row = document.createElement("div");
    row.className = "recent-item";

    const host = document.createElement("span");
    host.className = "mono";
    host.textContent = item.host || item.url;

    const badge = document.createElement("span");
    const v = String(item.verdict || "legitimate").toLowerCase();
    badge.className = `pill pill-${v}`;
    badge.textContent = v.toUpperCase();

    row.appendChild(host);
    row.appendChild(badge);
    recentList.appendChild(row);
  }
}

async function refreshPopup() {
  const cfg = await chrome.storage.local.get({
    enabled: true,
    autoWatch: true,
    apiBase: "http://127.0.0.1:8000/api",
    token: "",
    blockedHosts: [],
    recentScans: [],
    blockedCount: 0,
    watchedCount: 0,
    lastSyncAt: null,
    lastAuthError: "",
  });

  enabledToggle.checked = Boolean(cfg.enabled);
  autoWatchToggle.checked = Boolean(cfg.autoWatch);
  statusLabel.textContent = cfg.enabled ? "Active" : "Paused";
  watchedCountEl.textContent = String(cfg.watchedCount || 0);
  blockedCountEl.textContent = String(cfg.blockedCount || 0);
  rulesCountEl.textContent = String((cfg.blockedHosts || []).length);
  document.getElementById("api-base").value = cfg.apiBase;

  if (cfg.lastAuthError) {
    msgBox.textContent = cfg.lastAuthError;
  }

  if (cfg.token) {
    authBox.style.display = "none";
    connectedBox.style.display = "flex";
    syncStatusEl.textContent = cfg.lastSyncAt
      ? `Synced: ${new Date(cfg.lastSyncAt).toLocaleTimeString()}`
      : "Connected to backend";
  } else {
    authBox.style.display = "block";
    connectedBox.style.display = "none";
  }

  renderRecentScans(cfg.recentScans);

  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  if (tab?.url) {
    currentTabUrl = tab.url;
    try {
      tabHostEl.textContent = new URL(tab.url).hostname || tab.url;
    } catch {
      tabHostEl.textContent = tab.url;
    }
  }
}

enabledToggle.addEventListener("change", async () => {
  await chrome.runtime.sendMessage({ type: "TOGGLE_ENABLED", enabled: enabledToggle.checked });
  await refreshPopup();
});

autoWatchToggle.addEventListener("change", async () => {
  await chrome.runtime.sendMessage({ type: "TOGGLE_AUTO_WATCH", autoWatch: autoWatchToggle.checked });
  await refreshPopup();
});

document.getElementById("scan-tab-btn").addEventListener("click", async () => {
  if (!currentTabUrl) return;
  tabVerdictEl.textContent = "Checking...";
  const res = await chrome.runtime.sendMessage({ type: "SCAN_CURRENT_URL", url: currentTabUrl });
  tabVerdictEl.textContent = res ? `${res.verdict.toUpperCase()} · ${res.reason}` : "Unavailable";
  await refreshPopup();
});

document.getElementById("login-btn").addEventListener("click", async () => {
  msgBox.textContent = "";
  const apiBase = document.getElementById("api-base").value.trim().replace(/\/+$/, "");
  const email = document.getElementById("email-input").value.trim();
  const password = document.getElementById("password-input").value;
  if (!email || !password) {
    msgBox.textContent = "Enter email and password.";
    return;
  }

  try {
    const form = new URLSearchParams();
    form.set("username", email);
    form.set("password", password);
    const resp = await fetch(`${apiBase}/auth/login`, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: form,
    });
    if (!resp.ok) {
      msgBox.textContent = "Login failed. Check credentials.";
      return;
    }
    const data = await resp.json();
    await chrome.storage.local.set({
      apiBase,
      token: data.access_token,
      autoWatch: true,
      deviceRegistered: false,
      lastAuthError: "",
    });
    await chrome.runtime.sendMessage({ type: "SYNC_NOW" });
    msgBox.textContent = "Connected — Chrome browsing is now watched automatically.";
    await refreshPopup();
  } catch (err) {
    msgBox.textContent = `Connection failed: ${err}`;
  }
});

document.getElementById("sync-btn").addEventListener("click", async () => {
  msgBox.textContent = "Syncing...";
  const res = await chrome.runtime.sendMessage({ type: "SYNC_NOW" });
  msgBox.textContent = res?.ok ? `Synced ${res.count} blocked hosts.` : `Sync failed: ${res?.reason || "unknown"}`;
  await refreshPopup();
});

document.getElementById("logout-btn").addEventListener("click", async () => {
  await chrome.storage.local.set({ token: "", deviceRegistered: false });
  await refreshPopup();
});

void refreshPopup();
