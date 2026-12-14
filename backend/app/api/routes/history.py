from typing import Literal, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.database import get_db
from app.models.scan_history import ScanHistory
from app.models.user import User
from app.schemas.history import HistoryPage, ScanOut

router = APIRouter(prefix="/history", tags=["History"])


@router.get("", response_model=HistoryPage)
def list_history(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    verdict: Optional[Literal["legitimate", "suspicious", "phishing"]] = None,
    q: Optional[str] = Query(None, max_length=100, description="Search host or URL"),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    query = select(ScanHistory).where(ScanHistory.user_id == user.id)
    if verdict:
        query = query.where(ScanHistory.verdict == verdict)
    if q and q.strip():
        needle = q.strip()
        query = query.where(
            or_(
                ScanHistory.host.icontains(needle, autoescape=True),
                ScanHistory.url.icontains(needle, autoescape=True),
            )
        )

    total = db.scalar(select(func.count()).select_from(query.subquery()))
    items = db.scalars(
        query.order_by(ScanHistory.created_at.desc(), ScanHistory.id.desc())
        .offset((page - 1) * page_size)
        .limit(page_size)
    ).all()
    return {"items": items, "total": total, "page": page, "page_size": page_size}


def _get_own_scan(db: Session, user: User, scan_id: str) -> ScanHistory:
    scan = db.scalar(
        select(ScanHistory).where(ScanHistory.scan_id == scan_id, ScanHistory.user_id == user.id)
    )
    if scan is None:
        raise HTTPException(status_code=404, detail="Scan not found")
    return scan


@router.get("/{scan_id}", response_model=ScanOut)
def get_history_item(
    scan_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return _get_own_scan(db, user, scan_id)


@router.delete("/{scan_id}", status_code=204)
def delete_history_item(
    scan_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    scan = _get_own_scan(db, user, scan_id)
    db.delete(scan)
    db.commit()
    return Response(status_code=204)
