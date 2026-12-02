import json

import joblib
import numpy as np
import pandas as pd
from sklearn.base import clone
from sklearn.metrics import confusion_matrix
from sklearn.model_selection import GroupKFold

TARGET_FPR = 0.05  # legit sites-la max 5% mattum thappa block aagalaam

train = pd.read_csv("data/features/train.csv")
test = pd.read_csv("data/features/test.csv")
FEATURES = json.load(open("models/feature_columns.json"))

X_train, y_train, g_train = train[FEATURES], train["label"], train["group"]
X_test, y_test = test[FEATURES], test["label"]

model = joblib.load("models/best_model.joblib")

# ---------- 0. has_at check ----------
print("has_at mean (label-wise) in TRAIN:")
print(train.groupby("label")["has_at"].mean().round(4))
print("has_at=1 irukkura rows:", int(train["has_at"].sum()), "/", len(train))

# ---------- 1. Out-of-fold probabilities (train, domain-wise) ----------
oof = np.zeros(len(train))
for tr_idx, va_idx in GroupKFold(n_splits=5).split(X_train, y_train, groups=g_train):
    m = clone(model)
    m.fit(X_train.iloc[tr_idx], y_train.iloc[tr_idx])
    oof[va_idx] = m.predict_proba(X_train.iloc[va_idx])[:, 1]


def rates(y_true, proba, thr):
    pred = (proba >= thr).astype(int)
    tn, fp, fn, tp = confusion_matrix(y_true, pred).ravel()
    recall = tp / (tp + fn)
    fpr = fp / (fp + tn)
    precision = tp / (tp + fp) if (tp + fp) else 0.0
    return precision, recall, fpr


# ---------- 2. Threshold table ----------
print("\nThreshold table (train OOF):")
print("thr    precision  recall   FPR")
for thr in [0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9]:
    p, r, f = rates(y_train, oof, thr)
    print(f"{thr:.2f}   {p:.3f}      {r:.3f}    {f:.3f}")

# ---------- 3. Best threshold: highest recall with FPR <= TARGET ----------
best_thr, best_recall = None, -1
for thr in np.arange(0.05, 0.99, 0.01):
    p, r, f = rates(y_train, oof, thr)
    if f <= TARGET_FPR and r > best_recall:
        best_thr, best_recall = float(round(thr, 2)), r

if best_thr is None:
    print(f"\nFPR <= {TARGET_FPR} kudukkura threshold illa. Model improve pannanum.")
    best_thr = 0.5
else:
    p, r, f = rates(y_train, oof, best_thr)
    print(f"\nChosen threshold: {best_thr}  (OOF recall={r:.3f}, FPR={f:.3f})")

# ---------- 4. Test set: oru thadava mattum ----------
proba_test = model.predict_proba(X_test)[:, 1]
p, r, f = rates(y_test, proba_test, best_thr)
print(f"\nTEST @ threshold {best_thr}: precision={p:.3f} recall={r:.3f} FPR={f:.3f}")
p5, r5, f5 = rates(y_test, proba_test, 0.5)
print(f"TEST @ threshold 0.50: precision={p5:.3f} recall={r5:.3f} FPR={f5:.3f}")

# ---------- 5. Save threshold ----------
with open("models/model_info.json") as fh:
    info = json.load(fh)
info["threshold"] = best_thr
info["threshold_selected_by"] = f"Train OOF, max recall with FPR <= {TARGET_FPR}"
info["test_at_threshold"] = {
    "precision": round(p, 4),
    "recall": round(r, 4),
    "fpr": round(f, 4),
}
with open("models/model_info.json", "w") as fh:
    json.dump(info, fh, indent=2)
print("\nmodels/model_info.json update aachu.")