from datetime import datetime
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import require_admin
from app.core.database import get_db
from app.models.threat_feed_run import ThreatFeedRun
from app.models.user import User
from app.services.audit_service import audit
from app.services.threat_intel_service import sync_threat_feed

router = APIRouter(
    prefix="/admin/threat-intel",
    tags=["Admin Threat Intelligence"],
    dependencies=[Depends(require_admin)],
)


class ThreatSyncRequest(BaseModel):
    source: Literal["urlhaus", "phishtank", "custom_list"] = "urlhaus"
    live_fetch: bool = False
    entries: Optional[list[str]] = Field(default=None, max_length=2500)
    raw_payload: Optional[str] = Field(default=None, max_length=1_000_000)
    confidence: float = Field(default=0.92, ge=0.0, le=1.0)


class ThreatFeedRunOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    source: str
    status: str
    fetched_count: int
    added_count: int
    updated_count: int
    skipped_count: int
    error_message: Optional[str]
    started_at: datetime
    finished_at: Optional[datetime]


class ThreatFeedRunPage(BaseModel):
    items: list[ThreatFeedRunOut]
    total: int
    page: int
    page_size: int


@router.post("/sync", response_model=ThreatFeedRunOut)
def trigger_threat_intel_sync(
    payload: ThreatSyncRequest,
    request: Request,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    if not payload.live_fetch and not payload.entries and not payload.raw_payload:
        raise HTTPException(
            status_code=400,
            detail="Provide entries, raw_payload, or set live_fetch=true for configured feed",
        )

    run = sync_threat_feed(
        db=db,
        source=payload.source,
        entries=payload.entries,
        raw_payload=payload.raw_payload,
        live_fetch=payload.live_fetch,
        confidence=payload.confidence,
    )
    audit(
        db,
        "admin_sync_threat_intel",
        request,
        user_id=admin.id,
        target=payload.source,
        detail=f"status={run.status}, added={run.added_count}, updated={run.updated_count}",
    )
    return run


@router.get("/runs", response_model=ThreatFeedRunPage)
def list_threat_intel_runs(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
):
    query = select(ThreatFeedRun)
    total = db.scalar(select(func.count()).select_from(query.subquery())) or 0
    items = db.scalars(
        query.order_by(ThreatFeedRun.id.desc()).offset((page - 1) * page_size).limit(page_size)
    ).all()
    return {"items": items, "total": total, "page": page, "page_size": page_size}
