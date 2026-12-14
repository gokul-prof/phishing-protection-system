from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.api.deps import get_current_user
from app.core.database import get_db
from app.models.alert import Alert
from app.models.scan_history import ScanHistory
from app.models.user import User
from app.schemas.stats import MyStats, UserDailyStat

router = APIRouter(prefix="/stats", tags=["Statistics"])


@router.get("/me", response_model=MyStats)
def my_stats(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    """Login panna user-oda own scan counts mattum. Vera user-oda data varaadhu."""
    by_verdict = {"legitimate": 0, "suspicious": 0, "phishing": 0}
    rows = db.execute(
        select(ScanHistory.verdict, func.count())
        .where(ScanHistory.user_id == user.id)
        .group_by(ScanHistory.verdict)
    ).all()
    for verdict, n in rows:
        by_verdict[verdict] = n

    since = datetime.now(timezone.utc) - timedelta(days=7)
    last_7_days = db.scalar(
        select(func.count())
        .select_from(ScanHistory)
        .where(ScanHistory.user_id == user.id, ScanHistory.created_at >= since)
    ) or 0
    unread = db.scalar(
        select(func.count())
        .select_from(Alert)
        .where(Alert.user_id == user.id, Alert.is_read.is_(False))
    ) or 0

    return MyStats(
        total_scans=sum(by_verdict.values()),
        scans_by_verdict=by_verdict,
        scans_last_7_days=last_7_days,
        unread_alerts=unread,
    )


@router.get("/me/daily", response_model=list[UserDailyStat])
def my_daily_stats(
    days: int = Query(14, ge=1, le=90),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Login panna user-oda naal-wise scan activity counts."""
    today = datetime.now(timezone.utc).date()
    start_date = today - timedelta(days=days - 1)
    since = datetime.combine(start_date, datetime.min.time(), tzinfo=timezone.utc)

    rows = db.execute(
        select(ScanHistory.created_at, ScanHistory.verdict).where(
            ScanHistory.user_id == user.id,
            ScanHistory.created_at >= since,
        )
    ).all()

    by_date = {
        start_date + timedelta(days=offset): {
            "legitimate": 0,
            "suspicious": 0,
            "phishing": 0,
        }
        for offset in range(days)
    }
    for created_at, verdict in rows:
        dt = created_at
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        bucket = dt.astimezone(timezone.utc).date()
        if bucket in by_date and verdict in by_date[bucket]:
            by_date[bucket][verdict] += 1

    return [UserDailyStat(stat_date=d, **counts) for d, counts in sorted(by_date.items())]
