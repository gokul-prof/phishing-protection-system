import json

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import require_admin
from app.core.database import get_db
from app.models.model_version import ModelVersion
from app.schemas.admin import ModelVersionOut
from app.services.model_registry_service import current_model_sha256, load_model_info

router = APIRouter(
    prefix="/admin/model-versions",
    tags=["Admin"],
    dependencies=[Depends(require_admin)],
)


def _test_metrics(row: ModelVersion) -> dict:
    if not row.metrics_json:
        return {}
    try:
        return json.loads(row.metrics_json).get("test_metrics", {})
    except ValueError:
        return {}


@router.get("", response_model=list[ModelVersionOut])
def list_model_versions(db: Session = Depends(get_db)):
    """Model version history. is_serving = ippo serve aagura file-oda hash match aagudha."""
    serving = current_model_sha256()
    rows = db.scalars(select(ModelVersion).order_by(ModelVersion.id.desc())).all()

    if not rows:
        info = load_model_info()
        return [
            ModelVersionOut(
                version="unregistered",
                model_name=info["model_name"],
                threshold=float(info["threshold"]),
                train_rows=info.get("train_rows"),
                test_metrics=info.get("test_metrics", {}),
                artifact_sha256=serving,
                is_active=False,
                is_serving=True,
                notes="Run scripts\\register_model.py to record this model",
                created_at=None,
            )
        ]

    return [
        ModelVersionOut(
            version=r.version,
            model_name=r.model_name,
            threshold=r.threshold,
            train_rows=r.train_rows,
            test_metrics=_test_metrics(r),
            artifact_sha256=r.artifact_sha256,
            is_active=r.is_active,
            is_serving=(r.artifact_sha256 == serving),
            notes=r.notes,
            created_at=r.created_at,
        )
        for r in rows
    ]
