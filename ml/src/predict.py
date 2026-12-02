import json
import os
import sys

import joblib
import pandas as pd

from url_features import extract, get_host, normalize

# ---------- Model load ----------
model = joblib.load("models/best_model.joblib")
FEATURES = json.load(open("models/feature_columns.json"))
info = json.load(open("models/model_info.json"))

PHISHING_THR = info["threshold"]          # tune_threshold.py-la choose pannadhu (0.75)
SUSPICIOUS_THR = min(0.5, PHISHING_THR)   # 0.5-ku mela suspicious

# ---------- Allowlist: host EXACT match mattum (subdomain illa) ----------
ALLOWLIST = set()
if os.path.exists("data/raw/tranco.csv"):
    tr = pd.read_csv("data/raw/tranco.csv", header=None, names=["rank", "domain"], nrows=100_000)
    ALLOWLIST = set(tr["domain"].str.lower())


def predict_url(url):
    norm = normalize(url)
    try:
        host = get_host(norm)
        if not host or "." not in host:
            return {"url": url, "verdict": "invalid", "risk_score": None, "reason": "Valid URL illa"}
    except ValueError:
        return {"url": url, "verdict": "invalid", "risk_score": None, "reason": "Parse aagala"}

    if host in ALLOWLIST:
        return {"url": url, "verdict": "legitimate", "risk_score": 0.0,
                "reason": "Popular domain allowlist-la irukku"}

    feats = pd.DataFrame([extract(norm)])[FEATURES]
    score = float(model.predict_proba(feats)[0, 1])
    if score >= PHISHING_THR:
        verdict = "phishing"
    elif score >= SUSPICIOUS_THR:
        verdict = "suspicious"
    else:
        verdict = "legitimate"
    return {"url": url, "verdict": verdict, "risk_score": round(score, 3), "reason": "ML model"}


def verify_features():
    """Training features and predict-time features oththu irukkaa nu check pannum."""
    test = pd.read_csv("data/features/test.csv").head(500)
    new = pd.DataFrame([extract(u) for u in test["url"]])[FEATURES]
    diff = (new.values - test[FEATURES].values).__abs__().max()
    print("Max difference (0 irukkanum):", diff)


SAMPLES = [
    "https://www.google.com",
    "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
    "https://github.com/login",
    "https://docs.google.com/document/d/abc123/edit",
    "http://paypal-secure-login.verify-account-update.xyz/signin?id=88123",
    "http://192.168.10.5/bank/login.php",
    "https://secure-update-paypal.com.account-verify.top/webscr?cmd=login",
    "https://login-microsoftonline-365.weebly.com/",
    "https://www.amazon.in/dp/B08N5WRWNW",
    "http://user@free-gift-card-2026.top/claim",
]

if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "verify":
        verify_features()
    else:
        urls = sys.argv[1:] if len(sys.argv) > 1 else SAMPLES
        print(f"Thresholds: suspicious >= {SUSPICIOUS_THR}, phishing >= {PHISHING_THR}\n")
        for u in urls:
            r = predict_url(u)
            print(f"{r['verdict'].upper():11s} score={r['risk_score']}  {r['url']}  ({r['reason']})")