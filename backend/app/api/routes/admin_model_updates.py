import json
from datetime import datetime
from typing import Any, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from pydantic import BaseModel, Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import require_admin
from app.core.database import get_db
from app.models.model_candidate import ModelCandidate
from app.models.user import User
from app.schemas.admin import ModelVersionOut
from app.services.audit_service import audit
from app.services.model_registry_service import current_model_sha256
from app.services.model_update_service import (
    evaluate_candidate_update,
    promote_candidate_model,
)

router = APIRouter(
    prefix="/admin/model-updates",
    tags=["Admin Model Updates"],
    dependencies=[Depends(require_admin)],
)


class CandidateEvaluateRequest(BaseModel):
    dataset_relative_path: Optional[str] = Field(default=None, max_length=255)
    inline_rows: Optional[list[dict[str, Any]]] = Field(default=None, max_length=5000)
    max_rows: int = Field(default=4000, ge=50, le=20000)


class CandidateOut(BaseModel):
    candidate_id: str
    model_name: str
    dataset_source: str
    dataset_sha256: str
    train_rows: int
    test_rows: int
    threshold: float
    candidate_metrics: dict[str, Any]
    prod_metrics: dict[str, Any]
    passed_gate: bool
    gate_reason: str
    status: str
    promoted_at: Optional[datetime]
    created_at: datetime


class CandidatePage(BaseModel):
    items: list[CandidateOut]
    total: int
    page: int
    page_size: int


class PromoteCandidateRequest(BaseModel):
    force: bool = False
    notes: Optional[str] = Field(default=None, max_length=255)


class PromoteResponse(BaseModel):
    promoted_version: ModelVersionOut
    backup_version: str


def _to_candidate_out(row: ModelCandidate) -> CandidateOut:
    return CandidateOut(
        candidate_id=row.candidate_id,
        model_name=row.model_name,
        dataset_source=row.dataset_source,
        dataset_sha256=row.dataset_sha256,
        train_rows=row.train_rows,
        test_rows=row.test_rows,
        threshold=row.threshold,
        candidate_metrics=json.loads(row.candidate_metrics_json),
        prod_metrics=json.loads(row.prod_metrics_json),
        passed_gate=row.passed_gate,
        gate_reason=row.gate_reason,
        status=row.status,
        promoted_at=row.promoted_at,
        created_at=row.created_at,
    )


@router.post("/evaluate", response_model=CandidateOut, status_code=201)
def evaluate_candidate(
    payload: CandidateEvaluateRequest,
    request: Request,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    """Validate dataset, train candidate, compare with current production model without replacing prod."""
    try:
        row = evaluate_candidate_update(
            db=db,
            admin=admin,
            dataset_relative_path=payload.dataset_relative_path,
            inline_rows=payload.inline_rows,
            max_rows=payload.max_rows,
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc))

    audit(
        db,
        "admin_evaluate_model",
        request,
        user_id=admin.id,
        target=row.candidate_id,
        detail=f"passed_gate={row.passed_gate}",
    )
    return _to_candidate_out(row)


@router.get("/candidates", response_model=CandidatePage)
def list_candidates(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
):
    query = select(ModelCandidate)
    total = db.scalar(select(func.count()).select_from(query.subquery())) or 0
    rows = db.scalars(
        query.order_by(ModelCandidate.id.desc()).offset((page - 1) * page_size).limit(page_size)
    ).all()
    return {
        "items": [_to_candidate_out(r) for r in rows],
        "total": total,
        "page": page,
        "page_size": page_size,
    }


@router.post("/{candidate_id}/promote", response_model=PromoteResponse)
def promote_candidate(
    candidate_id: str,
    payload: PromoteCandidateRequest,
    request: Request,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    try:
        version_row, backup_version = promote_candidate_model(
            db=db,
            candidate_id=candidate_id,
            admin=admin,
            force=payload.force,
            notes=payload.notes,
        )
    except LookupError as exc:
        raise HTTPException(status_code=404, detail=str(exc))
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc))

    serving = current_model_sha256()
    promoted_out = ModelVersionOut(
        version=version_row.version,
        model_name=version_row.model_name,
        threshold=version_row.threshold,
        train_rows=version_row.train_rows,
        test_metrics=json.loads(version_row.metrics_json).get("test_metrics", {})
        if version_row.metrics_json
        else {},
        artifact_sha256=version_row.artifact_sha256,
        is_active=version_row.is_active,
        is_serving=(version_row.artifact_sha256 == serving),
        notes=version_row.notes,
        created_at=version_row.created_at,
    )
    audit(
        db,
        "admin_promote_model",
        request,
        user_id=admin.id,
        target=promoted_out.version,
        detail=f"candidate={candidate_id}, backup={backup_version}",
    )
    return PromoteResponse(promoted_version=promoted_out, backup_version=backup_version)
