import logging
from datetime import datetime, timezone

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models.scan_statistic import ScanStatistic
from app.models.threat_entry import ThreatEntry
from app.models.user import utcnow

logger = logging.getLogger("app.aggregates")


def _bump_statistic(db: Session, verdict: str) -> None:
    today = datetime.now(timezone.utc).date()
    row = db.scalar(
        select(ScanStatistic).where(
            ScanStatistic.stat_date == today, ScanStatistic.verdict == verdict
        )
    )
    if row is None:
        db.add(ScanStatistic(stat_date=today, verdict=verdict, count=1))
    else:
        row.count = ScanStatistic.count + 1  # database-la atomic-aa +1


def _upsert_threat(db: Session, host: str, score) -> None:
    row = db.scalar(select(ThreatEntry).where(ThreatEntry.host == host))
    now = utcnow()
    if row is None:
        db.add(
            ThreatEntry(
                host=host,
                source="model_detection",
                confidence=score,
                status="active",
                detections=1,
                first_seen_at=now,
                last_seen_at=now,
            )
        )
        return
    if row.status == "false_positive":
        return  # admin safe nu mark pannadhu, auto-aa maathaadhu
    row.detections = ThreatEntry.detections + 1
    row.last_seen_at = now
    if score is not None and (row.confidence is None or score > row.confidence):
        row.confidence = score
    if row.status == "expired":
        row.status = "active"


def update_aggregates(db: Session, result: dict) -> None:
    """Scan record aana apram call aagum. Fail aanaalum request-a break pannaadhu."""
    for _ in range(2):  # rendu request ore neram vandha, unique constraint error varum, retry
        try:
            _bump_statistic(db, result["verdict"])
            if result["verdict"] == "phishing":
                _upsert_threat(db, result["host"][:255], result["risk_score"])
            db.commit()
            return
        except IntegrityError:
            db.rollback()
        except Exception:
            db.rollback()
            logger.exception("aggregate update failed")
            return
    logger.warning("aggregate update gave up after retry")