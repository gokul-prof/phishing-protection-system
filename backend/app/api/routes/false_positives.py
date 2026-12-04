from fastapi import APIRouter, Depends, HTTPException, Query, Request
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.database import get_db
from app.core.rate_limit import rate_limit
from app.models.false_positive_report import FalsePositiveReport
from app.models.scan_history import ScanHistory
from app.models.user import User
from app.schemas.false_positive import (
    FalsePositiveCreate,
    FalsePositiveOut,
    FalsePositivePage,
)
from app.services.audit_service import audit

router = APIRouter(prefix="/false-positives", tags=["False Positives"])


@router.post(
    "",
    response_model=FalsePositiveOut,
    status_code=201,
    dependencies=[Depends(rate_limit("fp_report", 10))],
)
def report_false_positive(
    request: Request,
    payload: FalsePositiveCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    scan = db.scalar(
        select(ScanHistory).where(
            ScanHistory.scan_id == payload.scan_id, ScanHistory.user_id == user.id
        )
    )
    if scan is None:
        raise HTTPException(status_code=404, detail="Scan not found")
    if scan.verdict == "legitimate":
        raise HTTPException(
            status_code=400, detail="Only suspicious or phishing results can be reported"
        )

    existing = db.scalar(
        select(FalsePositiveReport).where(
            FalsePositiveReport.user_id == user.id,
            FalsePositiveReport.scan_id == scan.scan_id,
            FalsePositiveReport.status == "pending",
        )
    )
    if existing:
        raise HTTPException(status_code=409, detail="A report for this scan is already pending")

    report = FalsePositiveReport(
        user_id=user.id, scan_id=scan.scan_id, host=scan.host, comment=payload.comment
    )
    db.add(report)
    db.commit()
    db.refresh(report)
    audit(db, "fp_report", request, user_id=user.id, target=scan.host)
    return report


@router.get("", response_model=FalsePositivePage)
def my_reports(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    query = select(FalsePositiveReport).where(FalsePositiveReport.user_id == user.id)
    total = db.scalar(select(func.count()).select_from(query.subquery()))
    items = db.scalars(
        query.order_by(FalsePositiveReport.id.desc()).offset((page - 1) * page_size).limit(page_size)
    ).all()
    return {"items": items, "total": total, "page": page, "page_size": page_size}