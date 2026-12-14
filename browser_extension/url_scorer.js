export const DEFAULT_SAFE_HOSTS = new Set([
  "google.com",
  "www.google.com",
  "github.com",
  "microsoft.com",
  "apple.com",
  "wikipedia.org",
  "localhost",
  "127.0.0.1",
]);

const SUSPICIOUS_KEYWORDS = [
  "login",
  "signin",
  "verify",
  "secure",
  "account",
  "update",
  "bank",
  "paypal",
  "password",
  "confirm",
  "kyc",
  "wallet",
  "billing",
  "otp",
];

const RISKY_TLDS = new Set([".xyz", ".top", ".buzz", ".pw", ".click", ".tk", ".ml", ".cf", ".work"]);

export function extractHost(rawUrl) {
  try {
    const parsed = new URL(rawUrl);
    if (parsed.protocol !== "http:" && parsed.protocol !== "https:") return null;
    return parsed.hostname.toLowerCase();
  } catch {
    return null;
  }
}

export function stripUrlQuery(rawUrl) {
  try {
    const parsed = new URL(rawUrl);
    if (parsed.protocol !== "http:" && parsed.protocol !== "https:") return null;
    return `${parsed.origin}${parsed.pathname}`;
  } catch {
    return null;
  }
}

export function isInternalOrAppUrl(rawUrl, apiBase = "") {
  const host = extractHost(rawUrl);
  if (!host) return true;
  if (host === "localhost" || host === "127.0.0.1" || host === "::1" || host === "[::1]" || host === "0.0.0.0") {
    return true;
  }
  const cleanApi = String(apiBase || "").trim().replace(/\/+$/, "");
  if (cleanApi && rawUrl.startsWith(cleanApi)) {
    return true;
  }
  return false;
}

const SEARCH_PARAM_BY_HOST = [
  { match: (h) => h === "google.com" || h.endsWith(".google.com"), path: "/search", param: "q" },
  { match: (h) => h === "bing.com" || h.endsWith(".bing.com"), path: "/search", param: "q" },
  { match: (h) => h === "duckduckgo.com" || h.endsWith(".duckduckgo.com"), path: "/", param: "q" },
  { match: (h) => h === "search.yahoo.com", path: "/search", param: "p" },
];

export function extractSearchedUrl(rawUrl) {
  let parsed;
  try {
    parsed = new URL(rawUrl);
  } catch {
    return null;
  }
  if (parsed.protocol !== "http:" && parsed.protocol !== "https:") return null;
  const host = parsed.hostname.toLowerCase();
  const engine = SEARCH_PARAM_BY_HOST.find(
    (s) => s.match(host) && (s.path === "/" || parsed.pathname.startsWith(s.path))
  );
  if (!engine) return null;

  const q = (parsed.searchParams.get(engine.param) || "").trim();
  if (!q) return null;

  const explicitUrl = q.match(/https?:\/\/[^\s"'<>]+/i);
  if (explicitUrl) {
    return explicitUrl[0];
  }

  if (!/\s/.test(q) && /^([a-z0-9-]+\.)+[a-z]{2,}(:\d+)?(\/[^\s]*)?$/i.test(q)) {
    return `https://${q}`;
  }
  return null;
}

export function evaluateUrlHeuristic(rawUrl, blockedHosts = new Set(), allowHosts = new Set()) {
  const host = extractHost(rawUrl);
  if (!host) {
    return { verdict: "skip", host: null, reason: "Unsupported protocol" };
  }

  if (allowHosts.has(host) || DEFAULT_SAFE_HOSTS.has(host)) {
    return { verdict: "legitimate", host, score: 0, reason: "Allowlisted host" };
  }

  for (const blocked of blockedHosts) {
    if (host === blocked || host.endsWith(`.${blocked}`)) {
      return {
        verdict: "phishing",
        host,
        score: 0.97,
        reason: `Matched threat blocklist (${blocked})`,
      };
    }
  }

  let parsed;
  try {
    parsed = new URL(rawUrl);
  } catch {
    return { verdict: "skip", host: null, reason: "Invalid URL" };
  }

  const lower = rawUrl.toLowerCase();
  let risk = 0;
  const cues = [];

  if (/^\d{1,3}(\.\d{1,3}){3}$/.test(host)) {
    risk += 0.45;
    cues.push("raw IP host");
  }
  if (lower.includes("@")) {
    risk += 0.35;
    cues.push("@ authority trick");
  }
  if (host.includes("xn--")) {
    risk += 0.35;
    cues.push("punycode domain");
  }

  const kwHits = SUSPICIOUS_KEYWORDS.filter((k) => lower.includes(k));
  if (kwHits.length >= 2) {
    risk += 0.35;
    cues.push(`keywords (${kwHits.slice(0, 3).join(", ")})`);
  } else if (kwHits.length === 1) {
    risk += 0.15;
  }

  const hyphenCount = (host.match(/-/g) || []).length;
  if (hyphenCount >= 3) {
    risk += 0.25;
    cues.push("many hyphens");
  }

  if ([...RISKY_TLDS].some((tld) => host.endsWith(tld))) {
    risk += 0.25;
    cues.push("high-risk TLD");
  }

  if (parsed.protocol === "http:" && kwHits.length >= 1) {
    risk += 0.2;
    cues.push("unencrypted HTTP login keyword");
  }

  const score = Math.min(0.99, Number(risk.toFixed(3)));
  if (score >= 0.78) {
    return { verdict: "phishing", host, score, reason: cues.join(", ") || "High-risk URL heuristics" };
  }
  if (score >= 0.45) {
    return { verdict: "suspicious", host, score, reason: cues.join(", ") || "Suspicious URL signals" };
  }
  return { verdict: "legitimate", host, score, reason: "No phishing signals in local check" };
}

export function buildDeclarativeBlockRules(hosts, allowHosts, blockedPageBaseUrl, maxRules = 500) {
  const allowSet = new Set(allowHosts || []);
  const cleanHosts = [];
  const seen = new Set();

  for (const h of hosts || []) {
    const clean = String(h || "").trim().toLowerCase();
    if (!clean || !clean.includes(".") || seen.has(clean) || allowSet.has(clean) || DEFAULT_SAFE_HOSTS.has(clean)) {
      continue;
    }
    seen.add(clean);
    cleanHosts.push(clean);
    if (cleanHosts.length >= maxRules) break;
  }

  return cleanHosts.map((host, idx) => ({
    id: idx + 1,
    priority: 1,
    action: {
      type: "redirect",
      redirect: {
        url: `${blockedPageBaseUrl}?host=${encodeURIComponent(host)}&reason=${encodeURIComponent("Threat feed DNR block")}`,
      },
    },
    condition: {
      urlFilter: `||${host}^`,
      resourceTypes: ["main_frame"],
    },
  }));
}
