from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import APIRouter, Depends, Query, Request
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import require_admin
from app.core.database import get_db
from app.models.alert import Alert
from app.models.audit_log import AuditLog
from app.models.device import Device
from app.models.scan_history import ScanHistory
from app.models.scan_statistic import ScanStatistic
from app.models.threat_entry import ThreatEntry
from app.models.user import User
from app.schemas.admin import (
    AdminUserPage,
    AuditLogPage,
    DailyStat,
    ModelVersionOut,
    StatisticsOut,
    ThreatPage,
)
from app.services.audit_service import audit
from app.services.prediction_service import (
    ARTIFACT_DIR,
    PredictionService,
    get_prediction_service,
)

router = APIRouter(prefix="/admin", tags=["Admin"], dependencies=[Depends(require_admin)])


@router.get("/users", response_model=AdminUserPage)
def list_users(
    request: Request,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    q: Optional[str] = Query(None, max_length=100, description="Email search"),
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    query = select(User)
    if q:
        query = query.where(User.email.icontains(q, autoescape=True))
    total = db.scalar(select(func.count()).select_from(query.subquery()))
    items = db.scalars(
        query.order_by(User.id.desc()).offset((page - 1) * page_size).limit(page_size)
    ).all()
    audit(db, "admin_list_users", request, user_id=admin.id)
    return {"items": items, "total": total, "page": page, "page_size": page_size}


@router.get("/threats", response_model=ThreatPage)
def list_threats(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = Query("active", pattern="^(active|false_positive|expired)$"),
    db: Session = Depends(get_db),
):
    """threat_database-la irukkura hosts. Yaar scan pannaanga nu kaattaadhu."""
    query = select(ThreatEntry)
    if status:
        query = query.where(ThreatEntry.status == status)
    total = db.scalar(select(func.count()).select_from(query.subquery()))
    items = db.scalars(
        query.order_by(ThreatEntry.detections.desc(), ThreatEntry.last_seen_at.desc())
        .offset((page - 1) * page_size)
        .limit(page_size)
    ).all()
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


@router.get("/statistics/daily", response_model=list[DailyStat])
def daily_statistics(days: int = Query(7, ge=1, le=90), db: Session = Depends(get_db)):
    """scan_statistics table-la irundhu naal-wise counts (fast)."""
    since = datetime.now(timezone.utc).date() - timedelta(days=days - 1)
    rows = db.execute(
        select(ScanStatistic.stat_date, ScanStatistic.verdict, ScanStatistic.count)
        .where(ScanStatistic.stat_date >= since)
        .order_by(ScanStatistic.stat_date)
    ).all()
    by_date: dict = {}
    for stat_date, verdict, n in rows:
        by_date.setdefault(stat_date, {"legitimate": 0, "suspicious": 0, "phishing": 0})[verdict] = n
    return [DailyStat(stat_date=d, **counts) for d, counts in sorted(by_date.items())]


@router.get("/audit-logs", response_model=AuditLogPage)
def list_audit_logs(
    request: Request,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    action: Optional[str] = Query(None, max_length=50),
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    query = select(AuditLog)
    if action:
        query = query.where(AuditLog.action == action)
    total = db.scalar(select(func.count()).select_from(query.subquery()))
    items = db.scalars(
        query.order_by(AuditLog.id.desc()).offset((page - 1) * page_size).limit(page_size)
    ).all()
    audit(db, "admin_view_audit_logs", request, user_id=admin.id)
    return {"items": items, "total": total, "page": page, "page_size": page_size}


@router.get("/model-versions", response_model=list[ModelVersionOut])
def model_versions(service: PredictionService = Depends(get_prediction_service)):
    """Ippo oru current model mattum. Version history Step 5B-la varum."""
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