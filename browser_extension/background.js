import {
  buildDeclarativeBlockRules,
  evaluateUrlHeuristic,
  extractSearchedUrl,
  isInternalOrAppUrl,
  stripUrlQuery,
} from "./url_scorer.js";

const DEFAULT_API_BASE = "http://127.0.0.1:8000/api";
const SYNC_ALARM_NAME = "phishguard_sync_threats";
const WATCH_COOLDOWN_MS = 120_000;
const EVENT_COOLDOWN_MS = 60_000;

const recentWatchCache = new Map();
const recentEventCache = new Map();
const pendingTabWarnings = new Map();

function pruneCache(cache, ttlMs, maxSize = 200) {
  const now = Date.now();
  for (const [k, ts] of cache.entries()) {
    if (now - ts >= ttlMs) cache.delete(k);
  }
  while (cache.size > maxSize) {
    const oldest = cache.keys().next().value;
    cache.delete(oldest);
  }
}

async function getConfig() {
  return await chrome.storage.local.get({
    enabled: true,
    autoWatch: true,
    apiBase: DEFAULT_API_BASE,
    token: "",
    deviceRegistered: false,
    blockedHosts: [],
    allowHosts: [],
    recentScans: [],
    blockedCount: 0,
    watchedCount: 0,
    lastSyncAt: null,
    lastAuthError: "",
  });
}

async function markAuthExpired() {
  await chrome.storage.local.set({
    token: "",
    deviceRegistered: false,
    lastAuthError: "Session expired — please reconnect account.",
  });
  try {
    await chrome.action.setBadgeText({ text: "!" });
    await chrome.action.setBadgeBackgroundColor({ color: "#dc2626" });
  } catch {
    // Ignore if action badge API is unavailable
  }
}

async function clearAuthErrorBadge() {
  await chrome.storage.local.set({ lastAuthError: "" });
  try {
    await chrome.action.setBadgeText({ text: "" });
  } catch {
    // Ignore if action badge API is unavailable
  }
}

async function applyDnrRules(blockedHosts, allowHosts) {
  const existing = await chrome.declarativeNetRequest.getDynamicRules();
  const removeRuleIds = existing.map((r) => r.id);
  const blockedPageUrl = chrome.runtime.getURL("blocked.html");
  const addRules = buildDeclarativeBlockRules(blockedHosts, allowHosts, blockedPageUrl);
  await chrome.declarativeNetRequest.updateDynamicRules({ removeRuleIds, addRules });
}

export async function ensureExtensionDevice(cfgOverride = null) {
  const cfg = cfgOverride || (await getConfig());
  if (!cfg.token || cfg.deviceRegistered) return { ok: true };

  const base = cfg.apiBase.replace(/\/+$/, "");
  try {
    const listResp = await fetch(`${base}/devices`, {
      headers: { Authorization: `Bearer ${cfg.token}` },
    });
    if (listResp.status === 401) {
      await markAuthExpired();
      return { ok: false, reason: "Session expired" };
    }
    if (listResp.ok) {
      const devices = await listResp.json();
      if (Array.isArray(devices) && devices.some((d) => d.platform === "extension")) {
        await chrome.storage.local.set({ deviceRegistered: true });
        return { ok: true };
      }
    }

    const regResp = await fetch(`${base}/devices/register`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${cfg.token}`,
      },
      body: JSON.stringify({
        name: "Google Chrome Extension",
        platform: "extension",
        app_version: "1.0.0",
      }),
    });
    if (regResp.status === 401) {
      await markAuthExpired();
      return { ok: false, reason: "Session expired" };
    }
    if (regResp.ok) {
      await chrome.storage.local.set({ deviceRegistered: true });
      return { ok: true };
    }
    return { ok: false, reason: `HTTP ${regResp.status}` };
  } catch (err) {
    return { ok: false, reason: String(err) };
  }
}

export async function syncThreatFeedsFromBackend() {
  const cfg = await getConfig();
  if (!cfg.token) return { ok: false, reason: "Not signed in" };

  try {
    await ensureExtensionDevice(cfg);
    const resp = await fetch(`${cfg.apiBase.replace(/\/+$/, "")}/protection/threats?limit=500`, {
      headers: { Authorization: `Bearer ${cfg.token}` },
    });
    if (resp.status === 401) {
      await markAuthExpired();
      return { ok: false, reason: "Session expired" };
    }
    if (!resp.ok) return { ok: false, reason: `HTTP ${resp.status}` };
    const body = await resp.json();
    const blockedHosts = Array.isArray(body.blocked_hosts) ? body.blocked_hosts : [];
    const allowHosts = Array.isArray(body.allowlisted_hosts) ? body.allowlisted_hosts : [];
    const lastSyncAt = new Date().toISOString();

    await chrome.storage.local.set({ blockedHosts, allowHosts, lastSyncAt });
    await clearAuthErrorBadge();
    if (cfg.enabled) {
      await applyDnrRules(blockedHosts, allowHosts);
    }
    return { ok: true, count: blockedHosts.length, lastSyncAt };
  } catch (err) {
    return { ok: false, reason: String(err) };
  }
}

async function reportExtensionEvent(host, action, reason, cfgOverride = null) {
  const cfg = cfgOverride || (await getConfig());
  if (!cfg.token || !host || !host.includes(".")) return;

  pruneCache(recentEventCache, EVENT_COOLDOWN_MS);
  const key = `${host.toLowerCase()}:${action}`;
  if (recentEventCache.has(key)) return;
  recentEventCache.set(key, Date.now());

  try {
    const resp = await fetch(`${cfg.apiBase.replace(/\/+$/, "")}/protection/events`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${cfg.token}`,
      },
      body: JSON.stringify({
        source: "chrome_extension",
        events: [
          {
            domain: host.toLowerCase(),
            action,
            reason: String(reason || "Chrome protection").slice(0, 100),
            timestamp_ms: Date.now(),
          },
        ],
      }),
    });
    if (resp.status === 401) {
      await markAuthExpired();
    }
  } catch {
    // Ignore transient network failures so browsing continues uninterrupted
  }
}

async function recordExtensionScan(url, result, { countWatched = false, countBlocked = false } = {}) {
  const cfg = await getConfig();
  const cleanUrl = stripUrlQuery(url) || url.split("#")[0].split("?")[0];
  const entry = {
    url: cleanUrl,
    host: result.host,
    verdict: result.verdict,
    reason: result.reason,
    checkedAt: new Date().toISOString(),
  };
  const recentScans = [entry, ...(cfg.recentScans || [])].slice(0, 25);
  const blockedCount = countBlocked ? (cfg.blockedCount || 0) + 1 : cfg.blockedCount || 0;
  const watchedCount = countWatched ? (cfg.watchedCount || 0) + 1 : cfg.watchedCount || 0;
  await chrome.storage.local.set({ recentScans, blockedCount, watchedCount });
}

function notifyUser(title, message) {
  chrome.notifications.create({
    type: "basic",
    iconUrl: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==",
    title,
    message,
    priority: 2,
  });
}

async function detectViaBackend(strippedUrl, fallbackResult, cfg) {
  if (!cfg.token || !strippedUrl) return fallbackResult;

  try {
    const resp = await fetch(`${cfg.apiBase.replace(/\/+$/, "")}/detect`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${cfg.token}`,
      },
      body: JSON.stringify({ url: strippedUrl }),
    });
    if (resp.status === 401) {
      await markAuthExpired();
      return fallbackResult;
    }
    if (!resp.ok) return fallbackResult;
    return await resp.json();
  } catch {
    return fallbackResult;
  }
}

async function redirectTabToBlocked(tabId, host, reason) {
  const blockedUrl = `${chrome.runtime.getURL("blocked.html")}?host=${encodeURIComponent(
    host
  )}&reason=${encodeURIComponent(reason)}`;
  try {
    await chrome.tabs.update(tabId, { url: blockedUrl });
  } catch {
    // Tab may have been closed before redirect completed
  }
}

async function pushSearchBannerWarning(tabId, host, verdict, reason) {
  const payload = {
    type: "SHOW_PAGE_WARNING",
    host,
    verdict,
    reason,
    createdAt: Date.now(),
  };
  pendingTabWarnings.set(tabId, payload);
  try {
    await chrome.tabs.sendMessage(tabId, payload);
  } catch {
    // content.js will pick up pendingTabWarnings via GET_TAB_WARNING on document_idle
  }
}

async function inspectTargetUrl(tabId, rawUrl, { isSearchQuery = false } = {}) {
  const cfg = await getConfig();
  if (!cfg.enabled) return;
  if (isInternalOrAppUrl(rawUrl, cfg.apiBase)) return;

  const localRes = evaluateUrlHeuristic(
    rawUrl,
    new Set(cfg.blockedHosts || []),
    new Set(cfg.allowHosts || [])
  );
  if (localRes.verdict === "skip") return;

  const strippedUrl = stripUrlQuery(rawUrl);
  if (!strippedUrl) return;

  // 1. Instant local block on high-risk heuristic or synced threat list
  if (localRes.verdict === "phishing") {
    await recordExtensionScan(strippedUrl, localRes, { countWatched: true, countBlocked: true });
    await reportExtensionEvent(localRes.host, "blocked", localRes.reason, cfg);
    if (isSearchQuery) {
      notifyUser("PhishGuard AI Search Alert", `Searched link ${localRes.host} is dangerous: ${localRes.reason}`);
      await pushSearchBannerWarning(tabId, localRes.host, "phishing", localRes.reason);
    } else {
      notifyUser("PhishGuard AI Blocked Phishing Site", `${localRes.host}: ${localRes.reason}`);
      await redirectTabToBlocked(tabId, localRes.host, localRes.reason);
    }
    return;
  }

  // 2. Deduplicate repeated navigations to the exact same path within cooldown
  const cacheKey = `${isSearchQuery ? "search:" : ""}${strippedUrl}`;
  pruneCache(recentWatchCache, WATCH_COOLDOWN_MS);
  if (recentWatchCache.has(cacheKey) && localRes.verdict !== "suspicious") {
    return;
  }
  recentWatchCache.set(cacheKey, Date.now());

  // 3. Auto-watch via Backend ML + Threat Intelligence when connected
  let finalRes = localRes;
  if (cfg.token && cfg.autoWatch) {
    finalRes = await detectViaBackend(strippedUrl, localRes, cfg);
  }

  const isPhishing = finalRes.verdict === "phishing";
  await recordExtensionScan(strippedUrl, finalRes, {
    countWatched: true,
    countBlocked: isPhishing,
  });

  if (isPhishing) {
    recentEventCache.set(`${finalRes.host.toLowerCase()}:blocked`, Date.now());
    if (isSearchQuery) {
      notifyUser("PhishGuard AI Search Alert", `Searched link ${finalRes.host} is phishing: ${finalRes.reason}`);
      await pushSearchBannerWarning(tabId, finalRes.host, "phishing", finalRes.reason);
    } else {
      notifyUser("PhishGuard AI Blocked Phishing Site", `${finalRes.host}: ${finalRes.reason}`);
      await redirectTabToBlocked(tabId, finalRes.host, finalRes.reason);
    }
  } else if (finalRes.verdict === "suspicious") {
    notifyUser("PhishGuard AI Warning", `${finalRes.host} looks suspicious: ${finalRes.reason}`);
    if (isSearchQuery) {
      await pushSearchBannerWarning(tabId, finalRes.host, "suspicious", finalRes.reason);
    }
  }
}

async function handleNavigation(tabId, rawUrl) {
  const searchedUrl = extractSearchedUrl(rawUrl);
  if (searchedUrl) {
    await inspectTargetUrl(tabId, searchedUrl, { isSearchQuery: true });
    return;
  }
  await inspectTargetUrl(tabId, rawUrl, { isSearchQuery: false });
}

async function initBackground() {
  await chrome.alarms.create(SYNC_ALARM_NAME, { periodInMinutes: 15 });
  const cfg = await getConfig();
  if (cfg.enabled) {
    await applyDnrRules(cfg.blockedHosts, cfg.allowHosts);
  }
  if (cfg.token) {
    void syncThreatFeedsFromBackend();
  }
}

chrome.runtime.onInstalled.addListener(() => {
  void initBackground();
});

chrome.runtime.onStartup.addListener(() => {
  void initBackground();
});

chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === SYNC_ALARM_NAME) {
    void syncThreatFeedsFromBackend();
  }
});

chrome.webNavigation.onBeforeNavigate.addListener((details) => {
  if (details.frameId !== 0) return;
  void handleNavigation(details.tabId, details.url);
});

chrome.webNavigation.onHistoryStateUpdated.addListener((details) => {
  if (details.frameId !== 0) return;
  void handleNavigation(details.tabId, details.url);
});

chrome.tabs.onRemoved.addListener((tabId) => {
  pendingTabWarnings.delete(tabId);
});

chrome.runtime.onMessage.addListener((msg, sender, sendResponse) => {
  if (msg?.type === "SYNC_NOW") {
    void syncThreatFeedsFromBackend().then(sendResponse);
    return true;
  }
  if (msg?.type === "TOGGLE_ENABLED") {
    void (async () => {
      const enabled = Boolean(msg.enabled);
      await chrome.storage.local.set({ enabled });
      const cfg = await getConfig();
      if (enabled) {
        await applyDnrRules(cfg.blockedHosts, cfg.allowHosts);
      } else {
        await applyDnrRules([], []);
      }
      sendResponse({ enabled });
    })();
    return true;
  }
  if (msg?.type === "TOGGLE_AUTO_WATCH") {
    void (async () => {
      const autoWatch = Boolean(msg.autoWatch);
      await chrome.storage.local.set({ autoWatch });
      sendResponse({ autoWatch });
    })();
    return true;
  }
  if (msg?.type === "GET_TAB_WARNING") {
    const tabId = sender?.tab?.id;
    const item = tabId != null ? pendingTabWarnings.get(tabId) : null;
    if (item && Date.now() - item.createdAt < 30_000) {
      pendingTabWarnings.delete(tabId);
      sendResponse(item);
    } else {
      sendResponse(null);
    }
    return false;
  }
  if (msg?.type === "REPORT_DNR_BLOCK") {
    void (async () => {
      const host = String(msg.host || "").trim().toLowerCase();
      const reason = String(msg.reason || "Threat feed DNR block");
      if (!host) {
        sendResponse({ ok: false });
        return;
      }
      const cfg = await getConfig();
      const alreadyReported = recentEventCache.has(`${host}:blocked`);
      if (!alreadyReported) {
        await recordExtensionScan(
          `https://${host}`,
          { host, verdict: "phishing", reason },
          { countWatched: true, countBlocked: true }
        );
        await reportExtensionEvent(host, "blocked", reason, cfg);
      }
      sendResponse({ ok: true });
    })();
    return true;
  }
  if (msg?.type === "FORM_WARNING") {
    void (async () => {
      const host = String(msg.host || "").trim().toLowerCase();
      const reason = Array.isArray(msg.warnings) && msg.warnings[0]
        ? String(msg.warnings[0])
        : "Suspicious login form detected";
      if (!host) {
        sendResponse({ ok: false });
        return;
      }
      const cfg = await getConfig();
      notifyUser("PhishGuard AI Form Warning", `${host}: ${reason}`);
      await reportExtensionEvent(host, "warned", reason, cfg);
      sendResponse({ ok: true });
    })();
    return true;
  }
  if (msg?.type === "SCAN_CURRENT_URL") {
    void (async () => {
      const cfg = await getConfig();
      const targetUrl = extractSearchedUrl(msg.url) || msg.url;
      const localRes = evaluateUrlHeuristic(
        targetUrl,
        new Set(cfg.blockedHosts || []),
        new Set(cfg.allowHosts || [])
      );
      const stripped = stripUrlQuery(targetUrl);
      const finalRes =
        cfg.token && localRes.verdict !== "skip" && stripped && !isInternalOrAppUrl(targetUrl, cfg.apiBase)
          ? await detectViaBackend(stripped, localRes, cfg)
          : localRes;
      if (finalRes.verdict !== "skip") {
        await recordExtensionScan(stripped || targetUrl, finalRes, { countWatched: true });
      }
      sendResponse(finalRes);
    })();
    return true;
  }
  return false;
});
