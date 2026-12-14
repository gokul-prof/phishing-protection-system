import assert from "node:assert/strict";
import test from "node:test";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const { extractHttpHost, formatBadge } = require("../SafariWebExtension/Resources/background.js");

test("extractHttpHost parses http and https URLs cleanly", () => {
  assert.equal(extractHttpHost("https://Login.Example.COM./path?x=1"), "login.example.com");
  assert.equal(extractHttpHost("http://phishing-test.invalid"), "phishing-test.invalid");
  assert.equal(extractHttpHost("safari-extension://abc"), null);
  assert.equal(extractHttpHost("about:blank"), null);
  assert.equal(extractHttpHost(""), null);
});

test("formatBadge maps verdicts to badge text and color", () => {
  assert.deepEqual(formatBadge("blocked"), { text: "!", color: "#C62828" });
  assert.deepEqual(formatBadge("suspicious"), { text: "?", color: "#EF6C00" });
  assert.deepEqual(formatBadge("allowed"), { text: "", color: "#2E7D32" });
});
