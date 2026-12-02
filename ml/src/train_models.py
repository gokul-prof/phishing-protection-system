import json
import os

import joblib
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from sklearn.base import clone
from sklearn.ensemble import RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    ConfusionMatrixDisplay,
    accuracy_score,
    confusion_matrix,
    f1_score,
    precision_score,
    recall_score,
    roc_auc_score,
    roc_curve,
)
from sklearn.model_selection import GroupKFold
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.tree import DecisionTreeClassifier
from xgboost import XGBClassifier

SEED = 42
os.makedirs("models", exist_ok=True)
os.makedirs("reports/model", exist_ok=True)

# ---------- 1. Data load ----------
train = pd.read_csv("data/features/train.csv")
test = pd.read_csv("data/features/test.csv")

FEATURES = [c for c in train.columns if c not in ("url", "label", "group")]
X_train, y_train, g_train = train[FEATURES], train["label"], train["group"]
X_test, y_test = test[FEATURES], test["label"]
print("Features:", len(FEATURES))
print("Train:", X_train.shape, "| Test:", X_test.shape)

neg, pos = (y_train == 0).sum(), (y_train == 1).sum()

# ---------- 2. Models ----------
models = {
    "LogisticRegression": make_pipeline(
        StandardScaler(),
        LogisticRegression(max_iter=2000, class_weight="balanced"),
    ),
    "DecisionTree": DecisionTreeClassifier(
        max_depth=12, min_samples_leaf=5, class_weight="balanced", random_state=SEED
    ),
    "RandomForest": RandomForestClassifier(
        n_estimators=300, min_samples_leaf=2, class_weight="balanced",
        n_jobs=-1, random_state=SEED,
    ),
    "XGBoost": XGBClassifier(
        n_estimators=300, max_depth=6, learning_rate=0.1, subsample=0.8,
        colsample_bytree=0.8, scale_pos_weight=neg / pos,
        eval_metric="logloss", random_state=SEED, n_jobs=-1,
    ),
}


def metrics(y_true, pred, proba):
    tn, fp, fn, tp = confusion_matrix(y_true, pred).ravel()
    return {
        "accuracy": accuracy_score(y_true, pred),
        "precision": precision_score(y_true, pred),
        "recall": recall_score(y_true, pred),
        "f1": f1_score(y_true, pred),
        "roc_auc": roc_auc_score(y_true, proba),
        "fpr": fp / (fp + tn),  # legitimate site-a phishing nu thappa sonna %
    }


# ---------- 3. Cross-validation (domain-wise) ----------
print("\n=== GroupKFold CV (5 folds, train data mattum) ===")
gkf = GroupKFold(n_splits=5)
cv_rows = {}
for name, model in models.items():
    fold_scores = []
    for tr_idx, va_idx in gkf.split(X_train, y_train, groups=g_train):
        m = clone(model)
        m.fit(X_train.iloc[tr_idx], y_train.iloc[tr_idx])
        proba = m.predict_proba(X_train.iloc[va_idx])[:, 1]
        pred = (proba >= 0.5).astype(int)
        fold_scores.append(metrics(y_train.iloc[va_idx], pred, proba))
    cv_rows[name] = pd.DataFrame(fold_scores).mean().to_dict()
    r = cv_rows[name]
    print(f"{name:20s} F1={r['f1']:.3f} Recall={r['recall']:.3f} FPR={r['fpr']:.3f} AUC={r['roc_auc']:.3f}")

cv_df = pd.DataFrame(cv_rows).T
best_name = cv_df["f1"].idxmax()
print("\nBest model (CV F1 padi):", best_name)

# ---------- 4. Final test evaluation ----------
print("\n=== TEST SET (final report, oru thadava mattum) ===")
test_rows = {}
fig_roc, ax_roc = plt.subplots(figsize=(6, 5))
fitted = {}
for name, model in models.items():
    m = clone(model)
    m.fit(X_train, y_train)
    fitted[name] = m
    proba = m.predict_proba(X_test)[:, 1]
    pred = (proba >= 0.5).astype(int)
    test_rows[name] = metrics(y_test, pred, proba)

    cm = confusion_matrix(y_test, pred)
    disp = ConfusionMatrixDisplay(cm, display_labels=["Legitimate", "Phishing"])
    disp.plot(cmap="Blues", values_format="d")
    plt.title(f"Confusion Matrix: {name}")
    plt.tight_layout()
    plt.savefig(f"reports/model/cm_{name}.png", dpi=150)
    plt.close()

    fpr_c, tpr_c, _ = roc_curve(y_test, proba)
    ax_roc.plot(fpr_c, tpr_c, label=f"{name} (AUC={test_rows[name]['roc_auc']:.3f})")

ax_roc.plot([0, 1], [0, 1], "k--")
ax_roc.set_xlabel("False Positive Rate")
ax_roc.set_ylabel("True Positive Rate")
ax_roc.set_title("ROC Curves (test set)")
ax_roc.legend()
fig_roc.tight_layout()
fig_roc.savefig("reports/model/roc_curves.png", dpi=150)

test_df = pd.DataFrame(test_rows).T
pd.set_option("display.width", 200)
print(test_df.round(4))

cv_df.round(4).to_csv("reports/model/cv_results.csv")
test_df.round(4).to_csv("reports/model/test_results.csv")

# ---------- 5. Best model save ----------
best_model = fitted[best_name]
joblib.dump(best_model, "models/best_model.joblib")
with open("models/feature_columns.json", "w") as f:
    json.dump(FEATURES, f, indent=2)
with open("models/model_info.json", "w") as f:
    json.dump(
        {
            "model_name": best_name,
            "selected_by": "GroupKFold CV F1 (train only)",
            "threshold": 0.5,
            "test_metrics": {k: round(v, 4) for k, v in test_rows[best_name].items()},
            "train_rows": int(len(train)),
            "note": "Probability is a risk score, not a guarantee of safety.",
        },
        f,
        indent=2,
    )

# Feature importance (tree models)
est = best_model
if hasattr(est, "feature_importances_"):
    imp = pd.Series(est.feature_importances_, index=FEATURES).sort_values(ascending=False)
    print("\nTop 10 important features:")
    print(imp.head(10).round(4))

print("\nSaved: models/best_model.joblib, models/feature_columns.json, models/model_info.json")
print("Reports: reports/model/")