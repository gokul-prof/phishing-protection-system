from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import require_admin
from app.core.database import get_db
from app.models.alert import Alert
from app.models.device import Device
from app.models.scan_history import ScanHistory
from app.models.user import User
from app.schemas.admin import (
    AdminUserPage,
    ModelVersionOut,
    StatisticsOut,
    ThreatOut,
    ThreatPage,
)
from app.services.prediction_service import (
    ARTIFACT_DIR,
    PredictionService,
    get_prediction_service,
)

router = APIRouter(prefix="/admin", tags=["Admin"], dependencies=[Depends(require_admin)])


@router.get("/users", response_model=AdminUserPage)
def list_users(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    q: Optional[str] = Query(None, max_length=100, description="Email search"),
    db: Session = Depends(get_db),
):
    query = select(User)
    if q:
        query = query.where(User.email.icontains(q, autoescape=True))
    total = db.scalar(select(func.count()).select_from(query.subquery()))
    items = db.scalars(
        query.order_by(User.id.desc()).offset((page - 1) * page_size).limit(page_size)
    ).all()
    return {"items": items, "total": total, "page": page, "page_size": page_size}


@router.get("/threats", response_model=ThreatPage)
def list_threats(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Session = Depends(get_db),
):
    """Phishing nu detect aana hosts (ellaa users-um serthu). Yaar scan pannaanga nu kaattaadhu."""
    base = (
        select(
            ScanHistory.host.label("host"),
            func.count().label("detections"),
            func.max(ScanHistory.created_at).label("last_detected"),
            func.max(ScanHistory.risk_score).label("max_risk_score"),
        )
        .where(ScanHistory.verdict == "phishing")
        .group_by(ScanHistory.host)
    )
    total = db.scalar(select(func.count()).select_from(base.subquery()))
    rows = db.execute(
        base.order_by(func.count().desc(), func.max(ScanHistory.created_at).desc())
        .offset((page - 1) * page_size)
        .limit(page_size)
    ).all()
    items = [
        ThreatOut(
            host=r.host,
            detections=r.detections,
            last_detected=r.last_detected,
            max_risk_score=r.max_risk_score,
        )
        for r in rows
    ]
    return {"items": items, "total": total, "page": page, "page_size": page_size}


@router.get("/statistics", response_model=StatisticsOut)
def statistics(db: Session = Depends(get_db)):
    def count(stmt):
        return db.scalar(stmt) or 0

    by_verdict = {"legitimate": 0, "suspicious": 0, "phishing": 0}
    for verdict, n in db.execute(
        select(ScanHistory.verdict, func.count()).group_by(ScanHistory.verdict)
    ).all():
        by_verdict[verdict] = n

    since = datetime.now(timezone.utc) - timedelta(hours=24)
    return StatisticsOut(
        total_users=count(select(func.count()).select_from(User)),
        active_users=count(select(func.count()).select_from(User).where(User.is_active.is_(True))),
        total_devices=count(select(func.count()).select_from(Device)),
        total_scans=count(select(func.count()).select_from(ScanHistory)),
        scans_by_verdict=by_verdict,
        scans_last_24h=count(
            select(func.count()).select_from(ScanHistory).where(ScanHistory.created_at >= since)
        ),
        total_alerts=count(select(func.count()).select_from(Alert)),
        unread_alerts=count(select(func.count()).select_from(Alert).where(Alert.is_read.is_(False))),
    )


@router.get("/model-versions", response_model=list[ModelVersionOut])
def model_versions(service: PredictionService = Depends(get_prediction_service)):
    """Ippo oru current model mattum. Version history table Phase 5-la varum."""
    info = service.info
    model_file = ARTIFACT_DIR / "best_model.joblib"
    modified = (
        datetime.fromtimestamp(model_file.stat().st_mtime, tz=timezone.utc)
        if model_file.exists()
        else None
    )
    return [
        ModelVersionOut(
            version="current",
            model_name=info["model_name"],
            threshold=float(info["threshold"]),
            selected_by=info.get("selected_by"),
            train_rows=info.get("train_rows"),
            test_metrics=info.get("test_metrics", {}),
            model_file_modified=modified,
        )
    ]
