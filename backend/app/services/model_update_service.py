"""Controlled ML candidate dataset validation, evaluation, approval promotion & rollback."""

from __future__ import annotations

import hashlib
import json
import shutil
import uuid
from pathlib import Path
from typing import Any, Optional

import joblib
import pandas as pd
from sklearn.metrics import accuracy_score, confusion_matrix, f1_score, precision_score, recall_score, roc_auc_score
from sklearn.model_selection import GroupShuffleSplit
from sqlalchemy import select, update
from sqlalchemy.orm import Session
from xgboost import XGBClassifier

from app.ml.url_features import extract, get_host, normalize
from app.models.model_candidate import ModelCandidate
from app.models.model_version import ModelVersion
from app.models.user import User, utcnow
from app.services.model_registry_service import register_current_model
from app.services.prediction_service import ARTIFACT_DIR, reload_prediction_service

ROOT_DIR = Path(__file__).resolve().parents[3]
ML_DATA_DIR = (ROOT_DIR / "ml" / "data").resolve()
CANDIDATES_ROOT = (ARTIFACT_DIR / "candidates").resolve()
BACKUPS_ROOT = (ARTIFACT_DIR / "backups").resolve()


def _resolve_safe_dataset(relative_path: str) -> Path:
    candidate = (ML_DATA_DIR / relative_path.strip().lstrip("/\\")).resolve()
    if not candidate.is_relative_to(ML_DATA_DIR) or not candidate.is_file():
        raise ValueError("Dataset path must exist inside ml/data/")
    if candidate.suffix.lower() != ".csv":
        raise ValueError("Dataset file must be a CSV")
    return candidate


def _metrics_dict(y_true, proba, threshold: float) -> dict[str, float]:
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


def _evaluate_dataframe(
    df: pd.DataFrame,
    dataset_label: str,
    dataset_sha: str,
    max_rows: int = 6000,
    min_rows: int = 40,
) -> tuple[dict[str, Any], XGBClassifier, list[str]]:
    if not {"url", "label"}.issubset(df.columns):
        raise ValueError("Dataset must contain 'url' and 'label' columns")
    if df["url"].isna().any() or df["label"].isna().any():
        raise ValueError("Dataset contains null URL or label values")

    if len(df) > max_rows:
        df = df.sample(n=max_rows, random_state=42)

    feat_rows = []
    groups = []
    labels = []
    for raw_url, raw_label in zip(df["url"], df["label"]):
        label_int = int(raw_label)
        if label_int not in (0, 1):
            raise ValueError("Labels must be binary (0 or 1)")
        norm = normalize(str(raw_url))
        host = get_host(norm)
        if not host or "." not in host:
            continue
        feat_rows.append(extract(norm))
        groups.append(host)
        labels.append(label_int)

    if len(feat_rows) < min_rows:
        raise ValueError(f"Need at least {min_rows} valid rows; found {len(feat_rows)}")
    if len(set(labels)) < 2:
        raise ValueError("Dataset must include both legitimate (0) and phishing (1) labels")

    X = pd.DataFrame(feat_rows)
    y = pd.Series(labels)
    g = pd.Series(groups)
    if g.nunique() < 5:
        raise ValueError("Dataset requires at least 5 distinct domain groups for leak-free split")

    gss = GroupShuffleSplit(n_splits=1, test_size=0.2, random_state=42)
    tr_idx, te_idx = next(gss.split(X, y, groups=g))
    X_train, y_train = X.iloc[tr_idx], y.iloc[tr_idx]
    X_test, y_test = X.iloc[te_idx], y.iloc[te_idx]

    if len(set(y_train)) < 2 or len(set(y_test)) < 2:
        raise ValueError("Train/test split lost class balance; provide more diverse domains")

    prod_info = json.loads((ARTIFACT_DIR / "model_info.json").read_text(encoding="utf-8"))
    prod_features = json.loads((ARTIFACT_DIR / "feature_columns.json").read_text(encoding="utf-8"))
    threshold = float(prod_info.get("threshold", 0.78))
    prod_model = joblib.load(ARTIFACT_DIR / "best_model.joblib")

    neg = max(1, int((y_train == 0).sum()))
    pos = max(1, int((y_train == 1).sum()))
    candidate = XGBClassifier(
        n_estimators=150,
        max_depth=5,
        learning_rate=0.1,
        subsample=0.8,
        colsample_bytree=0.8,
        scale_pos_weight=neg / pos,
        eval_metric="logloss",
        random_state=42,
        n_jobs=1,
    )
    candidate.fit(X_train[prod_features], y_train)

    cand_proba = candidate.predict_proba(X_test[prod_features])[:, 1]
    prod_proba = prod_model.predict_proba(X_test[prod_features])[:, 1]

    cand_metrics = _metrics_dict(y_test, cand_proba, threshold)
    prod_metrics = _metrics_dict(y_test, prod_proba, threshold)

    gate_failures: list[str] = []
    if cand_metrics["f1"] < 0.75:
        gate_failures.append(f"F1 {cand_metrics['f1']} < 0.75")
    if cand_metrics["fpr"] > 0.15:
        gate_failures.append(f"FPR {cand_metrics['fpr']} > 0.15")
    if cand_metrics["f1"] < prod_metrics["f1"] - 0.02:
        gate_failures.append(
            f"Candidate F1 {cand_metrics['f1']} regressed below production {prod_metrics['f1']}"
        )
    if cand_metrics["roc_auc"] < prod_metrics["roc_auc"] - 0.02:
        gate_failures.append(
            f"Candidate ROC-AUC {cand_metrics['roc_auc']} regressed below production {prod_metrics['roc_auc']}"
        )

    passed = len(gate_failures) == 0
    gate_reason = (
        "Passed all release criteria (non-regression + FPR <= 15% + F1 >= 75%)"
        if passed
        else "; ".join(gate_failures)
    )

    summary = {
        "dataset_source": dataset_label,
        "dataset_sha256": dataset_sha,
        "train_rows": int(len(X_train)),
        "test_rows": int(len(X_test)),
        "threshold": threshold,
        "candidate_metrics": cand_metrics,
        "prod_metrics": prod_metrics,
        "passed_gate": passed,
        "gate_reason": gate_reason[:255],
    }
    return summary, candidate, prod_features


def evaluate_candidate_update(
    db: Session,
    admin: User,
    dataset_relative_path: Optional[str] = None,
    inline_rows: Optional[list[dict[str, Any]]] = None,
    max_rows: int = 6000,
) -> ModelCandidate:
    if inline_rows:
        df = pd.DataFrame(inline_rows)
        dataset_label = "inline_validated_batch"
        dataset_sha = hashlib.sha256(
            json.dumps(inline_rows, sort_keys=True).encode("utf-8")
        ).hexdigest()
        min_rows = 20
    else:
        rel = dataset_relative_path or "cleaned/urls_clean.csv"
        csv_path = _resolve_safe_dataset(rel)
        df = pd.read_csv(csv_path)
        dataset_label = rel
        dataset_sha = hashlib.sha256(csv_path.read_bytes()).hexdigest()
        min_rows = 100

    summary, candidate_model, features = _evaluate_dataframe(
        df=df,
        dataset_label=dataset_label,
        dataset_sha=dataset_sha,
        max_rows=max_rows,
        min_rows=min_rows,
    )

    candidate_id = f"cand-{uuid.uuid4().hex[:10]}"
    cand_dir = (CANDIDATES_ROOT / candidate_id).resolve()
    cand_dir.mkdir(parents=True, exist_ok=True)
    joblib.dump(candidate_model, cand_dir / "best_model.joblib")
    (cand_dir / "feature_columns.json").write_text(json.dumps(features), encoding="utf-8")
    (cand_dir / "model_info.json").write_text(
        json.dumps(
            {
                "model_name": "XGBoost-Candidate",
                "threshold": summary["threshold"],
                "train_rows": summary["train_rows"],
                "test_metrics": summary["candidate_metrics"],
                "selected_by": f"Controlled Update ({dataset_label})",
                "note": "Probability is a risk score, not a guarantee of safety.",
            },
            indent=2,
        ),
        encoding="utf-8",
    )

    row = ModelCandidate(
        candidate_id=candidate_id,
        model_name="XGBoost-Candidate",
        dataset_source=summary["dataset_source"][:255],
        dataset_sha256=summary["dataset_sha256"],
        train_rows=summary["train_rows"],
        test_rows=summary["test_rows"],
        threshold=summary["threshold"],
        candidate_metrics_json=json.dumps(summary["candidate_metrics"]),
        prod_metrics_json=json.dumps(summary["prod_metrics"]),
        passed_gate=summary["passed_gate"],
        gate_reason=summary["gate_reason"],
        status="passed_gate" if summary["passed_gate"] else "failed_gate",
        artifact_dir=str(cand_dir),
        created_by=admin.id,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return row


def _backup_current_production(db: Session) -> str:
    active_row, _ = register_current_model(db, activate=True, notes="Pre-update production snapshot")
    backup_dir = (BACKUPS_ROOT / active_row.version).resolve()
    backup_dir.mkdir(parents=True, exist_ok=True)
    for fname in ("best_model.joblib", "feature_columns.json", "model_info.json"):
        src = ARTIFACT_DIR / fname
        if src.is_file():
            shutil.copy2(src, backup_dir / fname)
    return active_row.version


def promote_candidate_model(
    db: Session,
    candidate_id: str,
    admin: User,
    force: bool = False,
    notes: Optional[str] = None,
) -> tuple[ModelVersion, str]:
    cand = db.scalar(select(ModelCandidate).where(ModelCandidate.candidate_id == candidate_id))
    if cand is None:
        raise LookupError("Candidate not found")
    if cand.status == "promoted":
        raise ValueError("Candidate is already promoted")
    if not cand.passed_gate and not force:
        raise ValueError(
            f"Candidate failed validation gate ({cand.gate_reason}). Pass force=true only for explicit override."
        )

    cand_dir = Path(cand.artifact_dir).resolve()
    if not cand_dir.is_relative_to(CANDIDATES_ROOT) or not (cand_dir / "best_model.joblib").is_file():
        raise ValueError("Candidate artifact files are missing")

    backup_version = _backup_current_production(db)

    for fname in ("best_model.joblib", "feature_columns.json", "model_info.json"):
        shutil.copy2(cand_dir / fname, ARTIFACT_DIR / fname)

    reload_prediction_service()
    new_version, _ = register_current_model(
        db,
        version=f"v-{cand.candidate_id}",
        activate=True,
        notes=(notes or f"Promoted from {cand.candidate_id} (backup: {backup_version})")[:255],
    )
    promoted_backup = (BACKUPS_ROOT / new_version.version).resolve()
    promoted_backup.mkdir(parents=True, exist_ok=True)
    for fname in ("best_model.joblib", "feature_columns.json", "model_info.json"):
        shutil.copy2(ARTIFACT_DIR / fname, promoted_backup / fname)

    cand.status = "promoted"
    cand.promoted_by = admin.id
    cand.promoted_at = utcnow()
    db.commit()
    db.refresh(new_version)
    return new_version, backup_version


def rollback_to_model_version(db: Session, version: str) -> ModelVersion:
    target = db.scalar(select(ModelVersion).where(ModelVersion.version == version))
    if target is None:
        raise LookupError("Model version not found")

    backup_dir = (BACKUPS_ROOT / target.version).resolve()
    if not backup_dir.is_relative_to(BACKUPS_ROOT) or not (backup_dir / "best_model.joblib").is_file():
        raise ValueError(f"No rollback snapshot files stored for version '{version}'")

    for fname in ("best_model.joblib", "feature_columns.json", "model_info.json"):
        src = backup_dir / fname
        if src.is_file():
            shutil.copy2(src, ARTIFACT_DIR / fname)

    db.execute(update(ModelVersion).where(ModelVersion.id != target.id).values(is_active=False))
    target.is_active = True
    db.commit()
    db.refresh(target)
    reload_prediction_service()
    return target
