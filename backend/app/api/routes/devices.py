from fastapi import APIRouter, Depends, HTTPException, Response
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.database import get_db
from app.models.device import Device
from app.models.user import User
from app.schemas.device import DeviceOut, DeviceRegister

router = APIRouter(prefix="/devices", tags=["Devices"])

MAX_DEVICES = 10


@router.post("/register", response_model=DeviceOut, status_code=201)
def register_device(
    payload: DeviceRegister,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    count = db.scalar(select(func.count()).select_from(Device).where(Device.user_id == user.id))
    if (count or 0) >= MAX_DEVICES:
        raise HTTPException(status_code=400, detail=f"Device limit reached (max {MAX_DEVICES})")

    device = Device(
        user_id=user.id,
        name=payload.name,
        platform=payload.platform,
        app_version=payload.app_version,
        push_token=payload.push_token,
    )
    db.add(device)
    db.commit()
    db.refresh(device)
    return device


@router.get("", response_model=list[DeviceOut])
def list_devices(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    return db.scalars(
        select(Device).where(Device.user_id == user.id).order_by(Device.registered_at.desc(), Device.id.desc())
    ).all()


@router.delete("/{device_id}", status_code=204)
def delete_device(
    device_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    device = db.scalar(select(Device).where(Device.device_id == device_id, Device.user_id == user.id))
    if device is None:
        raise HTTPException(status_code=404, detail="Device not found")
    db.delete(device)
    db.commit()
    return Response(status_code=204)