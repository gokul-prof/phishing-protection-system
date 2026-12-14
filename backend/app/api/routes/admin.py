from datetime import datetime, timedelta, timezone
from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from fastapi.responses import FileResponse
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.api.deps import require_admin
from app.core.database import get_db
from app.ml.url_features import get_host, normalize
from app.models.alert import Alert
from app.models.audit_log import AuditLog
from app.models.device import Device
from app.models.scan_history import ScanHistory
from app.models.scan_statistic import ScanStatistic
from app.models.threat_entry import ThreatEntry
from app.models.user import User, utcnow
from app.schemas.admin import (
    AdminThreatCreate,
    AdminThreatUpdate,
    AdminUserOut,
    AdminUserPage,
    AdminUserUpdate,
    AuditLogPage,
    DailyStat,
    DatasetOverviewOut,
    StatisticsOut,
    ThreatOut,
    ThreatPage,
)
from app.services.audit_service import audit
from app.services.dataset_service import get_dataset_overview, resolve_chart_path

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


@router.patch("/users/{user_id}", response_model=AdminUserOut)
def update_user(
    user_id: int,
    payload: AdminUserUpdate,
    request: Request,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    if payload.is_active is None and payload.role is None:
        raise HTTPException(status_code=400, detail="Provide is_active or role to update")

    target = db.get(User, user_id)
    if target is None:
        raise HTTPException(status_code=404, detail="User not found")

    if target.id == admin.id and (payload.is_active is False or payload.role == "user"):
        raise HTTPException(
            status_code=400,
            detail="Admins cannot deactivate or demote their own account",
        )

    changes: list[str] = []
    if payload.is_active is not None and payload.is_active != target.is_active:
        target.is_active = payload.is_active
        changes.append(f"is_active={payload.is_active}")
    if payload.role is not None and payload.role != target.role:
        target.role = payload.role
        changes.append(f"role={payload.role}")

    db.commit()
    db.refresh(target)
    audit(
        db,
        "admin_update_user",
        request,
        user_id=admin.id,
        target=target.email,
        detail=", ".join(changes) or "no_change",
    )
    return target


@router.get("/threats", response_model=ThreatPage)
def list_threats(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = Query("active", pattern="^(active|false_positive|expired|all)$"),
    q: Optional[str] = Query(None, max_length=100, description="Host search"),
    db: Session = Depends(get_db),
):
    """threat_database-la irukkura hosts. Yaar scan pannaanga nu kaattaadhu."""
    query = select(ThreatEntry)
    if status and status != "all":
        query = query.where(ThreatEntry.status == status)
    if q and q.strip():
        query = query.where(ThreatEntry.host.icontains(q.strip(), autoescape=True))
    total = db.scalar(select(func.count()).select_from(query.subquery()))
    items = db.scalars(
        query.order_by(ThreatEntry.detections.desc(), ThreatEntry.last_seen_at.desc())
        .offset((page - 1) * page_size)
        .limit(page_size)
    ).all()
    return {"items": items, "total": total, "page": page, "page_size": page_size}


def _clean_threat_host(raw: str) -> str:
    text = raw.strip()
    if any(ch.isspace() or ord(ch) < 32 for ch in text):
        raise HTTPException(status_code=400, detail="Host cannot contain whitespace or control chars")
    try:
        host = get_host(normalize(text))
    except ValueError:
        raise HTTPException(status_code=400, detail="Invalid host")
    if not host or "." not in host:
        raise HTTPException(status_code=400, detail="Provide a valid domain host")
    return host


@router.post("/threats", response_model=ThreatOut, status_code=201)
def create_threat(
    payload: AdminThreatCreate,
    request: Request,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    host = _clean_threat_host(payload.host)
    existing = db.scalar(select(ThreatEntry).where(ThreatEntry.host == host))
    if existing is not None:
        raise HTTPException(status_code=409, detail="Host already exists in threat database")

    entry = ThreatEntry(
        host=host,
        source=payload.source,
        confidence=payload.confidence,
        status=payload.status,
        detections=1,
    )
    db.add(entry)
    db.commit()
    db.refresh(entry)
    audit(
        db,
        "admin_add_threat",
        request,
        user_id=admin.id,
        target=host,
        detail=f"status={entry.status}, source={entry.source}",
    )
    return entry


@router.patch("/threats/{host}", response_model=ThreatOut)
def update_threat(
    host: str,
    payload: AdminThreatUpdate,
    request: Request,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    if payload.status is None and payload.source is None and payload.confidence is None:
        raise HTTPException(status_code=400, detail="Provide status, source, or confidence to update")

    clean_host = _clean_threat_host(host)
    entry = db.scalar(select(ThreatEntry).where(ThreatEntry.host == clean_host))
    if entry is None:
        raise HTTPException(status_code=404, detail="Threat host not found")

    changes: list[str] = []
    if payload.status is not None and payload.status != entry.status:
        entry.status = payload.status
        changes.append(f"status={payload.status}")
    if payload.source is not None and payload.source != entry.source:
        entry.source = payload.source
        changes.append(f"source={payload.source}")
    if payload.confidence is not None and payload.confidence != entry.confidence:
        entry.confidence = payload.confidence
        changes.append(f"confidence={payload.confidence}")
    entry.last_seen_at = utcnow()

    db.commit()
    db.refresh(entry)
    audit(
        db,
        "admin_update_threat",
        request,
        user_id=admin.id,
        target=entry.host,
        detail=", ".join(changes) or "no_change",
    )
    return entry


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


@router.get("/datasets", response_model=DatasetOverviewOut)
def dataset_overview():
    return get_dataset_overview()


@router.get("/datasets/charts/{category}/{filename}")
def dataset_chart(category: Literal["eda", "model"], filename: str):
    path = resolve_chart_path(category, filename)
    if path is None:
        raise HTTPException(status_code=404, detail="Chart not found")
    return FileResponse(path, media_type="image/png", filename=path.name)


@router.get("/audit-logs", response_model=AuditLogPage)
def list_audit_logs(
    request: Request,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    action: Optional[str] = Query(None, max_length=50),
    q: Optional[str] = Query(None, max_length=100, description="Search action/target/detail"),
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    query = select(AuditLog)
    if action:
        query = query.where(AuditLog.action == action)
    if q and q.strip():
        needle = q.strip()
        query = query.where(
            or_(
                AuditLog.action.icontains(needle, autoescape=True),
                AuditLog.target.icontains(needle, autoescape=True),
                AuditLog.detail.icontains(needle, autoescape=True),
            )
        )
    total = db.scalar(select(func.count()).select_from(query.subquery()))
    items = db.scalars(
        query.order_by(AuditLog.id.desc()).offset((page - 1) * page_size).limit(page_size)
    ).all()
    audit(db, "admin_view_audit_logs", request, user_id=admin.id)
    return {"items": items, "total": total, "page": page, "page_size": page_size}
