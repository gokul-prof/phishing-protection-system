from datetime import datetime, timedelta, timezone
from typing import Optional

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.database import get_db
from app.core.rate_limit import rate_limit
from app.ml.url_features import get_host, normalize
from app.models.device import Device
from app.models.protection_settings import ProtectionSettings
from app.models.scan_history import ScanHistory
from app.models.threat_entry import ThreatEntry
from app.models.user import User, utcnow
from app.schemas.protection import (
    ProtectionEventSyncOut,
    ProtectionEventSyncRequest,
    ProtectionPreferencesUpdate,
    ProtectionStatus,
    ThreatBlocklistOut,
)
from app.services.scan_service import record_scan

router = APIRouter(prefix="/protection", tags=["Protection"])


def _get_row(db: Session, user: User) -> Optional[ProtectionSettings]:
    return db.scalar(select(ProtectionSettings).where(ProtectionSettings.user_id == user.id))


def _status(db: Session, user: User, row: Optional[ProtectionSettings]) -> ProtectionStatus:
    count = db.scalar(select(func.count()).select_from(Device).where(Device.user_id == user.id))
    return ProtectionStatus(
        enabled=row.enabled if row else False,
        block_phishing=row.block_phishing if row else True,
        notify_suspicious=row.notify_suspicious if row else True,
        updated_at=row.updated_at if row else None,
        device_count=count or 0,
    )


def _set_enabled(db: Session, user: User, value: bool) -> ProtectionStatus:
    row = _get_row(db, user)
    if row is None:
        row = ProtectionSettings(user_id=user.id)
        db.add(row)
    row.enabled = value
    row.updated_at = utcnow()
    db.commit()
    db.refresh(row)
    return _status(db, user, row)


@router.get("/status", response_model=ProtectionStatus)
def protection_status(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return _status(db, user, _get_row(db, user))


@router.post("/enable", response_model=ProtectionStatus)
def enable_protection(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return _set_enabled(db, user, True)


@router.post("/disable", response_model=ProtectionStatus)
def disable_protection(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return _set_enabled(db, user, False)


@router.patch("/preferences", response_model=ProtectionStatus)
def update_preferences(
    payload: ProtectionPreferencesUpdate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Block phishing / suspicious alert preferences update pannum."""
    row = _get_row(db, user)
    if row is None:
        row = ProtectionSettings(user_id=user.id)
        db.add(row)
    if payload.block_phishing is not None:
        row.block_phishing = payload.block_phishing
    if payload.notify_suspicious is not None:
        row.notify_suspicious = payload.notify_suspicious
    row.updated_at = utcnow()
    db.commit()
    db.refresh(row)
    return _status(db, user, row)


@router.get(
    "/threats",
    response_model=ThreatBlocklistOut,
    dependencies=[Depends(rate_limit("protection_threats", 30))],
)
def threat_blocklist(
    limit: int = Query(1000, ge=1, le=5000),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Android/iOS/Extension local cache sync-kaaga active phishing hosts + safe overrides."""
    blocked = list(
        db.scalars(
            select(ThreatEntry.host)
            .where(ThreatEntry.status == "active")
            .order_by(ThreatEntry.detections.desc(), ThreatEntry.last_seen_at.desc())
            .limit(limit)
        ).all()
    )
    allowlisted = list(
        db.scalars(
            select(ThreatEntry.host)
            .where(ThreatEntry.status == "false_positive")
            .order_by(ThreatEntry.last_seen_at.desc())
            .limit(limit)
        ).all()
    )
    return ThreatBlocklistOut(
        blocked_hosts=blocked,
        allowlisted_hosts=allowlisted,
        count=len(blocked),
        updated_at=utcnow(),
    )


SOURCE_META = {
    "android_vpn": ("android-dns-vpn", "Android DNS VPN"),
    "ios_safari": ("ios-safari-ext", "iOS Safari"),
    "chrome_extension": ("chrome-extension", "Chrome Extension"),
}


@router.post(
    "/events",
    response_model=ProtectionEventSyncOut,
    dependencies=[Depends(rate_limit("protection_events", 30))],
)
def sync_protection_events(
    payload: ProtectionEventSyncRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Phone / browser background protection block/warn panna threat domains stats/history-la serkkum."""
    model_name, reason_prefix = SOURCE_META[payload.source]
    recorded = 0
    skipped = 0
    seen_in_batch: set[tuple[str, str]] = set()
    dedup_window = timedelta(seconds=60)

    for ev in payload.events:
        try:
            norm = normalize(f"https://{ev.domain.strip()}")
            host = get_host(norm)
        except ValueError:
            skipped += 1
            continue
        if not host or "." not in host:
            skipped += 1
            continue

        verdict = "phishing" if ev.action == "blocked" else "suspicious"
        key = (host, verdict)
        if key in seen_in_batch:
            skipped += 1
            continue

        event_dt = datetime.fromtimestamp(ev.timestamp_ms / 1000.0, tz=timezone.utc)
        now = utcnow()
        if event_dt > now:
            event_dt = now

        existing = db.scalar(
            select(ScanHistory.id).where(
                ScanHistory.user_id == user.id,
                ScanHistory.host == host,
                ScanHistory.verdict == verdict,
                ScanHistory.created_at >= event_dt - dedup_window,
            )
        )
        if existing is not None:
            seen_in_batch.add(key)
            skipped += 1
            continue

        result = {
            "url": f"https://{host}",
            "host": host,
            "verdict": verdict,
            "risk_score": 1.0 if verdict == "phishing" else 0.65,
            "reason": f"{reason_prefix}: {ev.reason}"[:100],
            "model_name": model_name,
        }
        record_scan(db, user, result)
        seen_in_batch.add(key)
        recorded += 1

    return ProtectionEventSyncOut(recorded=recorded, skipped=skipped)