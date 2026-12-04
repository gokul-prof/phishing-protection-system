import hashlib
import json
from functools import lru_cache
from typing import Optional

from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from app.models.model_version import ModelVersion
from app.services.prediction_service import ARTIFACT_DIR

MODEL_FILE = ARTIFACT_DIR / "best_model.joblib"
INFO_FILE = ARTIFACT_DIR / "model_info.json"


@lru_cache(maxsize=4)
def _sha_for(path: str, mtime_ns: int, size: int) -> str:
    """File maaraadha varaikkum hash thirumba compute aagaadhu (cache)."""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def current_model_sha256() -> str:
    st = MODEL_FILE.stat()
    return _sha_for(str(MODEL_FILE), st.st_mtime_ns, st.st_size)


def load_model_info() -> dict:
    return json.loads(INFO_FILE.read_text(encoding="utf-8"))


def register_current_model(
    db: Session,
    version: Optional[str] = None,
    activate: bool = False,
    notes: Optional[str] = None,
) -> tuple[ModelVersion, bool]:
    """Serve aagura model-a model_versions-la record pannum. (row, created) tharum.
    Same file (same hash) thirumba register panna duplicate aagaadhu."""
    sha = current_model_sha256()
    info = load_model_info()

    row = db.scalar(select(ModelVersion).where(ModelVersion.artifact_sha256 == sha))
    created = False
    if row is None:
        if version is None:
            n = db.scalar(select(func.count()).select_from(ModelVersion)) or 0
            version = f"v{n + 1}-{sha[:8]}"
        elif db.scalar(select(ModelVersion).where(ModelVersion.version == version)):
            raise ValueError(f"Version '{version}' already exists")

        row = ModelVersion(
            version=version,
            model_name=info["model_name"],
            threshold=float(info["threshold"]),
            train_rows=info.get("train_rows"),
            metrics_json=json.dumps(
                {
                    "test_metrics": info.get("test_metrics", {}),
                    "selected_by": info.get("selected_by"),
                    "threshold_selected_by": info.get("threshold_selected_by"),
                }
            ),
            artifact_sha256=sha,
            is_active=False,
            notes=notes[:255] if notes else None,
        )
        db.add(row)
        db.flush()
        created = True

    has_active = db.scalar(
        select(func.count()).select_from(ModelVersion).where(ModelVersion.is_active.is_(True))
    ) or 0
    if activate or has_active == 0:
        db.execute(update(ModelVersion).where(ModelVersion.id != row.id).values(is_active=False))
        row.is_active = True

    db.commit()
    db.refresh(row)
    return row, created
