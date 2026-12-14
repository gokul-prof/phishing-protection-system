"""Standalone controlled candidate dataset validation, training & evaluation (Phase 10E)."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

import joblib
import pandas as pd
from sklearn.metrics import accuracy_score, confusion_matrix, f1_score, precision_score, recall_score, roc_auc_score
from sklearn.model_selection import GroupShuffleSplit
from xgboost import XGBClassifier

from url_features import extract, get_host, normalize

MIN_F1 = 0.80
MAX_FPR = 0.12
NON_REGRESSION_TOLERANCE = 0.01


def validate_dataset(df: pd.DataFrame, min_rows: int = 100) -> list[str]:
    errors: list[str] = []
    if not {"url", "label"}.issubset(df.columns):
        return ["Dataset must include 'url' and 'label' columns."]
    if len(df) < min_rows:
        errors.append(f"Dataset has {len(df)} rows; minimum required is {min_rows}.")
    if df["url"].isna().any() or df["label"].isna().any():
        errors.append("Dataset contains null 'url' or 'label' values.")
    unique_labels = set(df["label"].astype(int).unique())
    if unique_labels != {0, 1}:
        errors.append(f"Labels must contain both 0 and 1 (found {sorted(unique_labels)}).")
    return errors


def evaluate_metrics(y_true, proba, threshold: float) -> dict[str, float]:
    pred = (proba >= threshold).astype(int)
    tn, fp, _, _ = confusion_matrix(y_true, pred, labels=[0, 1]).ravel()
    return {
        "accuracy": round(float(accuracy_score(y_true, pred)), 4),
        "precision": round(float(precision_score(y_true, pred, zero_division=0)), 4),
        "recall": round(float(recall_score(y_true, pred, zero_division=0)), 4),
        "f1": round(float(f1_score(y_true, pred, zero_division=0)), 4),
        "roc_auc": round(float(roc_auc_score(y_true, proba)), 4),
        "fpr": round(float(fp / (fp + tn)) if (fp + tn) > 0 else 0.0, 4),
    }


def train_and_compare_candidate(
    csv_path: Path,
    prod_model_path: Path,
    prod_info_path: Path,
    output_dir: Path,
    min_rows: int = 100,
) -> dict:
    df = pd.read_csv(csv_path)
    errors = validate_dataset(df, min_rows=min_rows)
    if errors:
        raise ValueError("; ".join(errors))

    feat_rows = []
    groups = []
    labels = []
    for raw_url, label in zip(df["url"], df["label"]):
        norm = normalize(raw_url)
        host = get_host(norm)
        if not host:
            continue
        feat_rows.append(extract(norm))
        groups.append(host)
        labels.append(int(label))

    X = pd.DataFrame(feat_rows)
    y = pd.Series(labels)
    g = pd.Series(groups)

    gss = GroupShuffleSplit(n_splits=1, test_size=0.2, random_state=42)
    tr_idx, te_idx = next(gss.split(X, y, groups=g))

    X_train, y_train = X.iloc[tr_idx], y.iloc[tr_idx]
    X_test, y_test = X.iloc[te_idx], y.iloc[te_idx]

    neg = max(1, int((y_train == 0).sum()))
    pos = max(1, int((y_train == 1).sum()))
    candidate = XGBClassifier(
        n_estimators=180,
        max_depth=5,
        learning_rate=0.1,
        subsample=0.8,
        colsample_bytree=0.8,
        scale_pos_weight=neg / pos,
        eval_metric="logloss",
        random_state=42,
        n_jobs=1,
    )
    candidate.fit(X_train, y_train)

    prod_info = json.loads(prod_info_path.read_text(encoding="utf-8"))
    threshold = float(prod_info.get("threshold", 0.78))
    prod_model = joblib.load(prod_model_path)

    cand_proba = candidate.predict_proba(X_test)[:, 1]
    prod_proba = prod_model.predict_proba(X_test)[:, 1]

    cand_metrics = evaluate_metrics(y_test, cand_proba, threshold)
    prod_metrics = evaluate_metrics(y_test, prod_proba, threshold)

    passed = (
        cand_metrics["f1"] >= MIN_F1
        and cand_metrics["fpr"] <= MAX_FPR
        and cand_metrics["f1"] >= prod_metrics["f1"] - NON_REGRESSION_TOLERANCE
        and cand_metrics["roc_auc"] >= prod_metrics["roc_auc"] - NON_REGRESSION_TOLERANCE
    )

    output_dir.mkdir(parents=True, exist_ok=True)
    joblib.dump(candidate, output_dir / "best_model.joblib")
    (output_dir / "feature_columns.json").write_text(json.dumps(list(X.columns)), encoding="utf-8")
    (output_dir / "model_info.json").write_text(
        json.dumps(
            {
                "model_name": "XGBoost-Candidate",
                "threshold": threshold,
                "train_rows": int(len(X_train)),
                "test_metrics": cand_metrics,
                "selected_by": "Controlled GroupShuffleSplit validation",
                "note": "Probability is a risk score, not a guarantee of safety.",
            },
            indent=2,
        ),
        encoding="utf-8",
    )

    dataset_sha = hashlib.sha256(csv_path.read_bytes()).hexdigest()
    return {
        "dataset_sha256": dataset_sha,
        "train_rows": int(len(X_train)),
        "test_rows": int(len(X_test)),
        "threshold": threshold,
        "candidate_metrics": cand_metrics,
        "prod_metrics": prod_metrics,
        "passed_gate": passed,
        "output_dir": str(output_dir),
    }


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[2]
    res = train_and_compare_candidate(
        csv_path=root / "ml" / "data" / "cleaned" / "urls_clean.csv",
        prod_model_path=root / "backend" / "ml_artifacts" / "best_model.joblib",
        prod_info_path=root / "backend" / "ml_artifacts" / "model_info.json",
        output_dir=root / "backend" / "ml_artifacts" / "candidates" / "cli_latest",
    )
    print(json.dumps(res, indent=2))
