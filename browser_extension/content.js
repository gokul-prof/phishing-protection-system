(() => {
  const BANNER_ID = "phishguard-mv3-dom-warning";

  function showBanner(text, background = "#991b1b") {
    const existing = document.getElementById(BANNER_ID);
    if (existing) existing.remove();

    const hostEl = document.createElement("div");
    hostEl.id = BANNER_ID;
    const shadow = hostEl.attachShadow({ mode: "closed" });

    const bar = document.createElement("div");
    bar.style.cssText = [
      "position:fixed",
      "top:0",
      "left:0",
      "right:0",
      "z-index:2147483647",
      `background:${background}`,
      "color:#ffffff",
      "font-family:system-ui,-apple-system,sans-serif",
      "font-size:13px",
      "padding:10px 16px",
      "display:flex",
      "align-items:center",
      "justify-content:space-between",
      "gap:12px",
      "box-shadow:0 4px 12px rgba(0,0,0,0.35)",
    ].join(";");

    const msg = document.createElement("span");
    msg.textContent = text;

    const closeBtn = document.createElement("button");
    closeBtn.type = "button";
    closeBtn.textContent = "Dismiss";
    closeBtn.style.cssText =
      "background:#ffffff;color:#1e293b;border:none;border-radius:6px;padding:4px 10px;font-weight:700;cursor:pointer;";
    closeBtn.addEventListener("click", () => hostEl.remove());

    bar.appendChild(msg);
    bar.appendChild(closeBtn);
    shadow.appendChild(bar);
    document.documentElement.appendChild(hostEl);
  }

  function inspectPageForms() {
    const forms = Array.from(document.querySelectorAll("form"));
    const pageHost = window.location.hostname.toLowerCase();
    const isHttp = window.location.protocol === "http:";
    const warnings = [];

    for (const form of forms) {
      const hasPassword = Boolean(form.querySelector('input[type="password"]'));
      if (!hasPassword) continue;

      if (isHttp) {
        warnings.push("Password form served over unencrypted HTTP");
      }

      const rawAction = (form.getAttribute("action") || "").trim();
      if (rawAction) {
        try {
          const actionUrl = new URL(rawAction, window.location.href);
          if (actionUrl.protocol === "http:") {
            warnings.push("Login form submits credentials over plain HTTP");
          }
          const targetHost = actionUrl.hostname.toLowerCase();
          if (targetHost && targetHost !== pageHost && !targetHost.endsWith(`.${pageHost}`)) {
            warnings.push(`Login form sends data to external domain (${targetHost})`);
          }
        } catch {
          // Ignore malformed action
        }
      }
    }

    if (warnings.length === 0) return;

    if (typeof chrome !== "undefined" && chrome.runtime?.sendMessage) {
      try {
        chrome.runtime.sendMessage({
          type: "FORM_WARNING",
          host: pageHost,
          warnings,
        });
      } catch {
        // Ignore if extension service worker is inactive
      }
    }

    showBanner(`PhishGuard AI Warning: ${warnings[0]}. Do not enter passwords unless you trust this site.`);
  }

  function renderSearchWarning(payload) {
    if (!payload || !payload.host) return;
    const isPhishing = payload.verdict === "phishing";
    const bg = isPhishing ? "#991b1b" : "#b45309";
    const label = isPhishing ? "DANGER (Phishing)" : "SUSPICIOUS";
    showBanner(
      `PhishGuard AI Search Alert [${label}]: "${payload.host}" (${payload.reason}). Avoid opening this link!`,
      bg
    );
  }

  if (typeof chrome !== "undefined" && chrome.runtime) {
    chrome.runtime.onMessage.addListener((msg) => {
      if (msg?.type === "SHOW_PAGE_WARNING") {
        renderSearchWarning(msg);
      }
    });
    try {
      chrome.runtime.sendMessage({ type: "GET_TAB_WARNING" }, (pending) => {
        if (!chrome.runtime.lastError && pending) {
          renderSearchWarning(pending);
        }
      });
    } catch {
      // Ignore if messaging unavailable
    }
  }

  inspectPageForms();
})();
