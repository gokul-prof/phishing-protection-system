from typing import Optional

from fastapi import APIRouter, Depends
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.database import get_db
from app.models.device import Device
from app.models.protection_settings import ProtectionSettings
from app.models.user import User, utcnow
from app.schemas.protection import ProtectionStatus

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