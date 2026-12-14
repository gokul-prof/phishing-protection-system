const APP_NATIVE_ID = "com.example.mobileApp";
const tabVerdicts = new Map();

function extractHttpHost(rawUrl) {
  if (!rawUrl || typeof rawUrl !== "string") return null;
  try {
    const parsed = new URL(rawUrl);
    if (parsed.protocol !== "http:" && parsed.protocol !== "https:") return null;
    return parsed.hostname.toLowerCase().replace(/\.+$/, "");
  } catch {
    return null;
  }
}

function formatBadge(verdict) {
  if (verdict === "blocked") return { text: "!", color: "#C62828" };
  if (verdict === "suspicious") return { text: "?", color: "#EF6C00" };
  return { text: "", color: "#2E7D32" };
}

function getBrowserApi() {
  if (typeof browser !== "undefined") return browser;
  if (typeof chrome !== "undefined") return chrome;
  return null;
}

async function sendNative(api, payload) {
  if (!api || !api.runtime || !api.runtime.sendNativeMessage) return null;
  try {
    return await api.runtime.sendNativeMessage(APP_NATIVE_ID, payload);
  } catch {
    return null;
  }
}

async function evaluateTabUrl(api, tabId, rawUrl) {
  const host = extractHttpHost(rawUrl);
  if (!host) return;

  const response = await sendNative(api, { type: "checkDomain", domain: host });
  if (!response) return;

  tabVerdicts.set(tabId, response);
  const badge = formatBadge(response.verdict);
  if (api.action && api.action.setBadgeText) {
    try {
      await api.action.setBadgeText({ tabId, text: badge.text });
      await api.action.setBadgeBackgroundColor({ tabId, color: badge.color });
    } catch {
      // Tab may already be closed
    }
  }

  if (response.verdict === "blocked" || response.verdict === "suspicious") {
    try {
      await api.tabs.sendMessage(tabId, { type: "showWarningBanner", verdict: response });
    } catch {
      // Content script may not be ready yet; content.js also queries on load
    }
  }
}

function registerExtensionListeners() {
  const api = getBrowserApi();
  if (!api) return;

  if (api.webNavigation && api.webNavigation.onCommitted) {
    api.webNavigation.onCommitted.addListener((details) => {
      if (details.frameId === 0) {
        evaluateTabUrl(api, details.tabId, details.url);
      }
    });
  }

  if (api.tabs && api.tabs.onRemoved) {
    api.tabs.onRemoved.addListener((tabId) => {
      tabVerdicts.delete(tabId);
    });
  }

  if (api.runtime && api.runtime.onMessage) {
    api.runtime.onMessage.addListener((message, sender, sendResponse) => {
      if (!message || typeof message !== "object") return false;

      if (message.type === "getTabStatus") {
        const tabId = message.tabId ?? sender?.tab?.id;
        Promise.all([
          Promise.resolve(tabVerdicts.get(tabId) || null),
          sendNative(api, { type: "getStatus" }),
        ]).then(([tabResult, appStatus]) => {
          sendResponse({ tabResult, appStatus });
        });
        return true;
      }

      if (message.type === "contentReady" && sender?.tab?.id != null) {
        const existing = tabVerdicts.get(sender.tab.id);
        if (existing) {
          sendResponse(existing);
          return false;
        }
        evaluateTabUrl(api, sender.tab.id, sender.tab.url).then(() => {
          sendResponse(tabVerdicts.get(sender.tab.id) || null);
        });
        return true;
      }

      return false;
    });
  }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { extractHttpHost, formatBadge };
} else {
  registerExtensionListeners();
}
