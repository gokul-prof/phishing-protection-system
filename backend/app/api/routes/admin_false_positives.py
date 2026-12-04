from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import require_admin
from app.core.database import get_db
from app.models.false_positive_report import FalsePositiveReport
from app.models.threat_entry import ThreatEntry
from app.models.user import User, utcnow
from app.schemas.false_positive import (
    AdminFalsePositiveOut,
    AdminFalsePositivePage,
    ReviewRequest,
)
from app.services.audit_service import audit

router = APIRouter(
    prefix="/admin/false-positives",
    tags=["Admin"],
    dependencies=[Depends(require_admin)],
)


@router.get("", response_model=AdminFalsePositivePage)
def list_reports(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = Query("pending", pattern="^(pending|approved|rejected)$"),
    db: Session = Depends(get_db),
):
    query = select(FalsePositiveReport)
    if status:
        query = query.where(FalsePositiveReport.status == status)
    total = db.scalar(select(func.count()).select_from(query.subquery()))
    items = db.scalars(
        query.order_by(FalsePositiveReport.id.desc()).offset((page - 1) * page_size).limit(page_size)
    ).all()
    return {"items": items, "total": total, "page": page, "page_size": page_size}


@router.patch("/{report_id}", response_model=AdminFalsePositiveOut)
def review_report(
    report_id: str,
    payload: ReviewRequest,
    request: Request,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    report = db.scalar(select(FalsePositiveReport).where(FalsePositiveReport.report_id == report_id))
    if report is None:
        raise HTTPException(status_code=404, detail="Report not found")
    if report.status != "pending":
        raise HTTPException(status_code=409, detail="Report already reviewed")

    report.status = payload.decision
    report.reviewed_by = admin.id
    report.reviewed_at = utcnow()

    if payload.decision == "approved":
        threat = db.scalar(select(ThreatEntry).where(ThreatEntry.host == report.host))
        if threat is None:
            db.add(
                ThreatEntry(host=report.host, source="admin", status="false_positive", detections=0)
            )
        else:
            threat.status = "false_positive"

    db.commit()
    db.refresh(report)
    audit(
        db,
        "admin_review_fp",
        request,
        user_id=admin.id,
        target=report.host,
        detail=payload.decision,
    )
    return report