(function () {
  if (window.top !== window) return;

  const api = typeof browser !== "undefined" ? browser : typeof chrome !== "undefined" ? chrome : null;
  if (!api || !api.runtime || !api.runtime.sendMessage) return;

  const BANNER_ID = "phishing-protection-safari-banner";

  function renderBanner(verdict) {
    if (!verdict || (verdict.verdict !== "blocked" && verdict.verdict !== "suspicious")) return;
    if (document.getElementById(BANNER_ID)) return;

    const hostEl = document.createElement("div");
    hostEl.id = BANNER_ID;
    const shadow = hostEl.attachShadow({ mode: "closed" });

    const isBlocked = verdict.verdict === "blocked";
    const wrapper = document.createElement("div");
    wrapper.style.cssText = [
      "position:fixed",
      "top:0",
      "left:0",
      "right:0",
      "z-index:2147483647",
      `background:${isBlocked ? "#B71C1C" : "#E65100"}`,
      "color:#FFFFFF",
      "font-family:-apple-system,BlinkMacSystemFont,sans-serif",
      "font-size:14px",
      "line-height:1.4",
      "padding:12px 16px",
      "box-shadow:0 4px 12px rgba(0,0,0,0.28)",
      "display:flex",
      "align-items:center",
      "justify-content:space-between",
      "gap:12px",
    ].join(";");

    const textBox = document.createElement("div");
    const title = document.createElement("strong");
    title.textContent = isBlocked
      ? "Phishing Warning: Known dangerous domain"
      : "Suspicious Website Warning";

    const detail = document.createElement("div");
    detail.style.fontSize = "12px";
    detail.style.opacity = "0.95";
    detail.textContent = `${verdict.domain || "This site"} — ${verdict.reason || "Check the address before entering passwords or banking details."}`;

    textBox.appendChild(title);
    textBox.appendChild(detail);

    const closeBtn = document.createElement("button");
    closeBtn.type = "button";
    closeBtn.textContent = "Dismiss";
    closeBtn.style.cssText = [
      "background:rgba(255,255,255,0.2)",
      "color:#FFFFFF",
      "border:1px solid rgba(255,255,255,0.45)",
      "border-radius:6px",
      "padding:6px 10px",
      "font-size:12px",
      "cursor:pointer",
      "flex-shrink:0",
    ].join(";");
    closeBtn.addEventListener("click", () => hostEl.remove());

    wrapper.appendChild(textBox);
    wrapper.appendChild(closeBtn);
    shadow.appendChild(wrapper);
    (document.body || document.documentElement).prepend(hostEl);
  }

  api.runtime.onMessage.addListener((message) => {
    if (message && message.type === "showWarningBanner") {
      renderBanner(message.verdict);
    }
  });

  api.runtime.sendMessage({ type: "contentReady" }, (verdict) => {
    if (verdict) renderBanner(verdict);
  });
})();
