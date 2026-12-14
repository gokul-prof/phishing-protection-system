import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";

import {
  buildDeclarativeBlockRules,
  evaluateUrlHeuristic,
  extractSearchedUrl,
  isInternalOrAppUrl,
  stripUrlQuery,
} from "../url_scorer.js";

const dir = path.dirname(fileURLToPath(import.meta.url));

test("manifest.json is valid MV3 with declarativeNetRequest and webNavigation", () => {
  const manifest = JSON.parse(fs.readFileSync(path.join(dir, "..", "manifest.json"), "utf8"));
  assert.equal(manifest.manifest_version, 3);
  assert.ok(manifest.permissions.includes("declarativeNetRequest"));
  assert.ok(manifest.permissions.includes("webNavigation"));
});

test("evaluateUrlHeuristic flags blocklisted, IP, and high-risk phishing URLs while allowing trusted hosts", () => {
  const blocklist = new Set(["evil-feed-domain.xyz"]);
  const blockedRes = evaluateUrlHeuristic("https://login.evil-feed-domain.xyz/auth", blocklist);
  assert.equal(blockedRes.verdict, "phishing");

  const ipRes = evaluateUrlHeuristic("http://198.51.100.42/paypal/login/verify");
  assert.equal(ipRes.verdict, "phishing");

  const safeRes = evaluateUrlHeuristic("https://www.google.com/search?q=security", blocklist);
  assert.equal(safeRes.verdict, "legitimate");
});

test("buildDeclarativeBlockRules excludes allowlisted hosts and targets main_frame redirect", () => {
  const rules = buildDeclarativeBlockRules(
    ["evil.xyz", "google.com", "evil.xyz", "bad-site.top"],
    ["bad-site.top"],
    "chrome-extension://abc/blocked.html"
  );
  assert.equal(rules.length, 1);
  assert.equal(rules[0].condition.urlFilter, "||evil.xyz^");
  assert.ok(rules[0].action.redirect.url.includes("blocked.html?host=evil.xyz"));
});

test("stripUrlQuery strips private query/fragment parameters and isInternalOrAppUrl skips localhost", () => {
  assert.equal(
    stripUrlQuery("https://example.com/login?token=secret#frag"),
    "https://example.com/login"
  );
  assert.equal(stripUrlQuery("chrome://extensions"), null);
  assert.equal(isInternalOrAppUrl("http://localhost:5173/history"), true);
  assert.equal(isInternalOrAppUrl("http://127.0.0.1:8000/docs"), true);
  assert.equal(isInternalOrAppUrl("https://example.com/path", "http://127.0.0.1:8000/api"), false);
});

test("extractSearchedUrl detects URL or domain searches on Chrome search engines while ignoring plain text", () => {
  assert.equal(
    extractSearchedUrl("https://www.google.com/search?q=http%3A%2F%2Fphishing-test.invalid"),
    "http://phishing-test.invalid"
  );
  assert.equal(
    extractSearchedUrl("https://www.google.com/search?q=matchup.buzz"),
    "https://matchup.buzz"
  );
  assert.equal(
    extractSearchedUrl("https://www.bing.com/search?q=check+https%3A%2F%2Fevil-login.invalid%2Fauth"),
    "https://evil-login.invalid/auth"
  );
  assert.equal(
    extractSearchedUrl("https://www.google.com/search?q=best+restaurants+chennai"),
    null
  );
});
