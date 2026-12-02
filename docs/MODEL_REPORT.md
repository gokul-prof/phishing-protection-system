# Model Evaluation Report (Phase 3)

## Setup
- Task: classify a URL string as phishing (1) or legitimate (0).
- Features: 26 URL-string features only. No website is visited at prediction time.
- Train/test split: domain-wise (no domain appears in both). Leakage check: 0 common domains, 0 common URLs.
- Class imbalance handled with class weights (class_weight / scale_pos_weight).

## Model selection
Models compared: Logistic Regression, Decision Tree, Random Forest, XGBoost.
Selection used 5-fold domain-wise cross-validation on the training set only (metric: F1).
The test set was used once, for the final report.

Selected model: **XGBoost**

## Cross-validation results (train, mean of 5 folds)
| model | accuracy | precision | recall | f1 | roc_auc | fpr |
|---|---|---|---|---|---|---|
| LogisticRegression | 0.7958 | 0.832 | 0.7466 | 0.7869 | 0.8755 | 0.1541 |
| DecisionTree | 0.8458 | 0.8745 | 0.8114 | 0.8417 | 0.8968 | 0.1192 |
| RandomForest | 0.8782 | 0.8925 | 0.8634 | 0.8776 | 0.9387 | 0.1066 |
| XGBoost | 0.8829 | 0.8956 | 0.8699 | 0.8825 | 0.9452 | 0.104 |

## Test results (threshold 0.5)
| model | accuracy | precision | recall | f1 | roc_auc | fpr |
|---|---|---|---|---|---|---|
| LogisticRegression | 0.7854 | 0.7992 | 0.726 | 0.7609 | 0.8613 | 0.1619 |
| DecisionTree | 0.8466 | 0.8547 | 0.8118 | 0.8327 | 0.8991 | 0.1225 |
| RandomForest | 0.8752 | 0.8745 | 0.8577 | 0.866 | 0.9383 | 0.1092 |
| XGBoost | 0.8781 | 0.8817 | 0.8555 | 0.8684 | 0.9455 | 0.1019 |

## Threshold policy
- Risk score >= 0.78: **Phishing** (strong warning)
- 0.5 to 0.78: **Suspicious** (soft warning)
- Below 0.5: **Legitimate**
- The phishing threshold was chosen on training out-of-fold predictions (max recall with FPR <= 5%).
- Test result at threshold 0.78: precision 0.9423, recall 0.7499, FPR 0.0407.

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
