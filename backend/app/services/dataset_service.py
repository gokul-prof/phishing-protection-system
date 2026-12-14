import csv
import json
import re
from functools import lru_cache
from pathlib import Path
from typing import Optional

from app.services.prediction_service import ARTIFACT_DIR

ROOT_DIR = Path(__file__).resolve().parents[3]
ML_DIR = ROOT_DIR / "ml"
DATA_DIR = ML_DIR / "data"
REPORTS_DIR = ML_DIR / "reports"
DATASET_NOTES_FILE = ROOT_DIR / "docs" / "DATASET_NOTES.md"

_PNG_NAME_RE = re.compile(r"^[A-Za-z0-9_.-]+\.png$")


@lru_cache(maxsize=8)
def _summarize_labeled_csv(path_str: str, mtime_ns: int, size: int) -> dict:
    total = 0
    legit = 0
    phish = 0
    sources: dict[str, int] = {}
    path_balance: dict[str, int] = {"with_path": 0, "without_path": 0}

    with open(path_str, "r", encoding="utf-8", errors="replace", newline="") as f:
        reader = csv.DictReader(f)
        for row in reader:
            total += 1
            label = str(row.get("label", "")).strip()
            if label == "0":
                legit += 1
            elif label == "1":
                phish += 1

            src = str(row.get("source", "")).strip()
            if src:
                sources[src] = sources.get(src, 0) + 1

            has_path = str(row.get("has_path", "")).strip().lower()
            if has_path in {"true", "1"}:
                path_balance["with_path"] += 1
            elif has_path in {"false", "0"}:
                path_balance["without_path"] += 1

    return {
        "rows": total,
        "legitimate_rows": legit,
        "phishing_rows": phish,
        "sources": sources,
        "path_balance": path_balance,
    }


@lru_cache(maxsize=4)
def _parse_benchmark_csv(path_str: str, mtime_ns: int, size: int) -> list[dict]:
    rows: list[dict] = []
    with open(path_str, "r", encoding="utf-8", newline="") as f:
        reader = csv.DictReader(f)
        for row in reader:
            model_name = (row.get("") or row.get("model") or "").strip()
            if not model_name:
                continue
            rows.append(
                {
                    "model": model_name,
                    "accuracy": float(row["accuracy"]),
                    "precision": float(row["precision"]),
                    "recall": float(row["recall"]),
                    "f1": float(row["f1"]),
                    "roc_auc": float(row["roc_auc"]),
                    "fpr": float(row["fpr"]),
                }
            )
    return rows


def _stat_labeled_file(path: Path, stage: str) -> Optional[dict]:
    if not path.is_file():
        return None
    st = path.stat()
    summary = _summarize_labeled_csv(str(path), st.st_mtime_ns, st.st_size)
    return {
        "name": path.name,
        "stage": stage,
        "size_bytes": st.st_size,
        "rows": summary["rows"],
        "legitimate_rows": summary["legitimate_rows"],
        "phishing_rows": summary["phishing_rows"],
    }


def _benchmark_rows(path: Path) -> list[dict]:
    if not path.is_file():
        return []
    st = path.stat()
    return _parse_benchmark_csv(str(path), st.st_mtime_ns, st.st_size)


def _friendly_chart_title(filename: str) -> str:
    stem = filename[:-4]
    if stem.startswith(("01_", "02_", "03_", "04_", "05_")):
        stem = stem[3:]
    if stem.startswith("cm_"):
        return f"Confusion Matrix: {stem[3:]}"
    return stem.replace("_", " ").title()


def get_dataset_overview() -> dict:
    files: list[dict] = []
    sources: dict[str, int] = {}
    path_balance: dict[str, int] = {}

    clean_path = DATA_DIR / "cleaned" / "urls_clean.csv"
    clean_meta = _stat_labeled_file(clean_path, "cleaned")
    if clean_meta:
        files.append(clean_meta)
        st = clean_path.stat()
        summary = _summarize_labeled_csv(str(clean_path), st.st_mtime_ns, st.st_size)
        sources = summary["sources"]
        path_balance = summary["path_balance"]

    for fname, stage in [
        ("features_all.csv", "features"),
        ("train.csv", "train_split"),
        ("test.csv", "test_split"),
    ]:
        meta = _stat_labeled_file(DATA_DIR / "features" / fname, stage)
        if meta:
            files.append(meta)

    raw_dir = DATA_DIR / "raw"
    if raw_dir.is_dir():
        for raw_file in sorted(raw_dir.iterdir()):
            if raw_file.is_file() and raw_file.name != ".gitkeep":
                files.append(
                    {
                        "name": raw_file.name,
                        "stage": "raw",
                        "size_bytes": raw_file.stat().st_size,
                        "rows": None,
                        "legitimate_rows": None,
        "phishing_rows": None,
                    }
                )

    feature_count = 0
    feat_file = ARTIFACT_DIR / "feature_columns.json"
    if feat_file.is_file():
        try:
            feature_count = len(json.loads(feat_file.read_text(encoding="utf-8")))
        except ValueError:
            feature_count = 0

    charts: list[dict] = []
    for category in ("eda", "model"):
        cat_dir = REPORTS_DIR / category
        if cat_dir.is_dir():
            for p in sorted(cat_dir.iterdir()):
                if p.is_file() and _PNG_NAME_RE.fullmatch(p.name):
                    charts.append(
                        {
                            "category": category,
                            "filename": p.name,
                            "title": _friendly_chart_title(p.name),
                        }
                    )

    notes_markdown = (
        DATASET_NOTES_FILE.read_text(encoding="utf-8") if DATASET_NOTES_FILE.is_file() else None
    )

    return {
        "available": bool(files),
        "files": files,
        "sources": sources,
        "path_balance": path_balance,
        "feature_count": feature_count,
        "cv_benchmarks": _benchmark_rows(REPORTS_DIR / "model" / "cv_results.csv"),
        "test_benchmarks": _benchmark_rows(REPORTS_DIR / "model" / "test_results.csv"),
        "charts": charts,
        "notes_markdown": notes_markdown,
    }


def resolve_chart_path(category: str, filename: str) -> Optional[Path]:
    if category not in {"eda", "model"}:
        return None
    if not _PNG_NAME_RE.fullmatch(filename):
        return None
    base_dir = (REPORTS_DIR / category).resolve()
    target = (base_dir / filename).resolve()
    if not target.is_relative_to(base_dir) or not target.is_file():
        return None
    return target
