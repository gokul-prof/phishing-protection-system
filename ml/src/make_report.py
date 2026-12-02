import json

import pandas as pd

cv = pd.read_csv("reports/model/cv_results.csv", index_col=0)
test = pd.read_csv("reports/model/test_results.csv", index_col=0)
info = json.load(open("models/model_info.json"))
features = json.load(open("models/feature_columns.json"))


def to_md(df):
    df = df.copy()
    df.insert(0, "model", df.index)
    head = "| " + " | ".join(df.columns) + " |"
    sep = "|" + "|".join(["---"] * len(df.columns)) + "|"
    rows = ["| " + " | ".join(str(v) for v in r) + " |" for r in df.values]
    return "\n".join([head, sep] + rows)


tm = info.get("test_at_threshold", {})

report = f"""# Model Evaluation Report (Phase 3)

## Setup
- Task: classify a URL string as phishing (1) or legitimate (0).
- Features: {len(features)} URL-string features only. No website is visited at prediction time.
- Train/test split: domain-wise (no domain appears in both). Leakage check: 0 common domains, 0 common URLs.
- Class imbalance handled with class weights (class_weight / scale_pos_weight).

## Model selection
Models compared: Logistic Regression, Decision Tree, Random Forest, XGBoost.
Selection used 5-fold domain-wise cross-validation on the training set only (metric: F1).
The test set was used once, for the final report.

Selected model: **{info['model_name']}**

## Cross-validation results (train, mean of 5 folds)
{to_md(cv)}

## Test results (threshold 0.5)
{to_md(test)}

## Threshold policy
- Risk score >= {info['threshold']}: **Phishing** (strong warning)
- 0.5 to {info['threshold']}: **Suspicious** (soft warning)
- Below 0.5: **Legitimate**
- The phishing threshold was chosen on training out-of-fold predictions (max recall with FPR <= 5%).
- Test result at threshold {info['threshold']}: precision {tm.get('precision')}, recall {tm.get('recall')}, FPR {tm.get('fpr')}.

## Figures
- Confusion matrices: ml/reports/model/cm_*.png
- ROC curves: ml/reports/model/roc_curves.png

## Limitations
- The risk score is a probability-like score, not a guarantee that a site is safe or malicious.
- URL text alone cannot separate every phishing URL from legitimate ones (for example pages on free hosting platforms).
- Phishing URLs come from 2026 PhishTank data; part of the legitimate URLs come from an older dataset.
- Popular domains are handled by an exact-host allowlist (Tranco top 100,000), not by the model.
- Phishing hosted on allowlisted or popular platforms needs threat feeds and page analysis (Phase 10).
- Checked on 5,000 unseen long-tail Tranco domains (bare domains only, no paths): 1.0% flagged phishing, 3.3% flagged suspicious or higher. Domains with a hyphen were flagged far more often (9.7%) than domains without (0.1%). Some flagged domains may be genuinely dubious, so this is not a pure false-positive rate.
- Legitimate URLs with paths on small sites were not tested at scale. Pages on free hosting platforms (blogspot, weebly, web.app) cannot be judged from URL text alone.
- Results should be re-checked on fresh, unseen URLs before any production claim.
"""

with open("../docs/MODEL_REPORT.md", "w", encoding="utf-8") as f:
    f.write(report)
print("Saved: docs/MODEL_REPORT.md")