const params = new URLSearchParams(window.location.search);
const blockedHost = params.get("host") || "";
const blockedReason = params.get("reason") || "Matched phishing threat detection rules.";

document.getElementById("blocked-host").textContent = blockedHost || "Unknown destination";
document.getElementById("blocked-reason").textContent = blockedReason;

if (blockedHost && typeof chrome !== "undefined" && chrome.runtime?.sendMessage) {
  try {
    chrome.runtime.sendMessage({
      type: "REPORT_DNR_BLOCK",
      host: blockedHost,
      reason: blockedReason,
    });
  } catch {
    // Ignore if extension messaging is unavailable
  }
}

document.getElementById("go-back-btn").addEventListener("click", () => {
  if (window.history.length > 1) window.history.back();
  else window.close();
});
