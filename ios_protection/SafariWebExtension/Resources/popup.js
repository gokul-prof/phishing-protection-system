(async function () {
  const api = typeof browser !== "undefined" ? browser : typeof chrome !== "undefined" ? chrome : null;
  if (!api || !api.tabs || !api.runtime) return;

  const badgeEl = document.getElementById("serviceBadge");
  const hostEl = document.getElementById("siteHost");
  const verdictEl = document.getElementById("siteVerdict");
  const blockedEl = document.getElementById("blockedCount");
  const warnedEl = document.getElementById("warnedCount");
  const rulesEl = document.getElementById("blocklistCount");

  const tabs = await api.tabs.query({ active: true, currentWindow: true });
  const activeTab = tabs && tabs[0];
  let hostname = "-";
  if (activeTab && activeTab.url) {
    try {
      hostname = new URL(activeTab.url).hostname || "-";
    } catch {
      hostname = "-";
    }
  }
  hostEl.textContent = hostname;

  api.runtime.sendMessage({ type: "getTabStatus", tabId: activeTab ? activeTab.id : null }, (res) => {
    const appStatus = res && res.appStatus;
    const tabResult = res && res.tabResult;

    if (appStatus) {
      badgeEl.textContent = appStatus.enabled ? "Active" : "Paused";
      blockedEl.textContent = String(appStatus.blockedCount ?? 0);
      warnedEl.textContent = String(appStatus.warnedCount ?? 0);
      rulesEl.textContent = String(appStatus.blocklistCount ?? 0);
    } else {
      badgeEl.textContent = "Unavailable";
    }

    if (tabResult && tabResult.verdict === "blocked") {
      verdictEl.textContent = `Blocked phishing domain (${tabResult.reason || "blocklist"})`;
    } else if (tabResult && tabResult.verdict === "suspicious") {
      verdictEl.textContent = `Suspicious domain (${tabResult.reason || "pattern alert"})`;
    } else if (appStatus && !appStatus.enabled) {
      verdictEl.textContent = "Protection is paused in the Phishing Protection app.";
    } else {
      verdictEl.textContent = "No domain warning signs found.";
    }
  });
})();
