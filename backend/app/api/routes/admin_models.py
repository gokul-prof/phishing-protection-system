import json

from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.deps import require_admin
from app.core.database import get_db
from app.models.model_version import ModelVersion
from app.models.user import User
from app.schemas.admin import ModelVersionOut, RegisterCurrentModelRequest
from app.services.audit_service import audit
from app.services.model_registry_service import (
    current_model_sha256,
    load_model_info,
    register_current_model,
)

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


def _to_out(row: ModelVersion, serving_sha: str) -> ModelVersionOut:
    return ModelVersionOut(
        version=row.version,
        model_name=row.model_name,
        threshold=row.threshold,
        train_rows=row.train_rows,
        test_metrics=_test_metrics(row),
        artifact_sha256=row.artifact_sha256,
        is_active=row.is_active,
        is_serving=(row.artifact_sha256 == serving_sha),
        notes=row.notes,
        created_at=row.created_at,
    )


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
                notes="Run scripts\\register_model.py or register from Admin Panel",
                created_at=None,
            )
        ]

    return [_to_out(r, serving) for r in rows]


@router.post("/register-current", response_model=ModelVersionOut, status_code=201)
def register_serving_model(
    payload: RegisterCurrentModelRequest,
    request: Request,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    try:
        row, _ = register_current_model(
            db,
            version=payload.version.strip() if payload.version else None,
            activate=payload.activate,
            notes=payload.notes.strip() if payload.notes else None,
        )
    except ValueError as exc:
        raise HTTPException(status_code=409, detail=str(exc))

    serving = current_model_sha256()
    out = _to_out(row, serving)
    audit(
        db,
        "register_model",
        request,
        user_id=admin.id,
        target=out.version,
        detail=f"activate={out.is_active}",
    )
    return out


@router.post("/{version}/rollback", response_model=ModelVersionOut)
def rollback_model(
    version: str,
    request: Request,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    from app.services.model_update_service import rollback_to_model_version

    try:
        row = rollback_to_model_version(db, version.strip())
    except LookupError as exc:
        raise HTTPException(status_code=404, detail=str(exc))
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc))

    serving = current_model_sha256()
    out = _to_out(row, serving)
    audit(
        db,
        "admin_rollback_model",
        request,
        user_id=admin.id,
        target=out.version,
        detail=f"sha256={serving[:12]}",
    )
    return out
