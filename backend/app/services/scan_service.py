import uuid
from typing import Optional

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.alert import Alert
from app.models.scan_history import ScanHistory
from app.models.user import User
from app.services.aggregate_service import update_aggregates


def strip_query(url: str) -> str:
    """?query and #fragment remove pannum (privacy)."""
    return url.split("#", 1)[0].split("?", 1)[0]


def find_previous_scan(db: Session, user: User, url: str) -> Optional[ScanHistory]:
    """Return latest matching scan for this user to flag duplicate submissions."""
    cleaned = strip_query(url)[:2048]
    return db.scalar(
        select(ScanHistory)
        .where(ScanHistory.user_id == user.id, ScanHistory.url == cleaned)
        .order_by(ScanHistory.created_at.desc(), ScanHistory.id.desc())
        .limit(1)
    )


def record_scan(db: Session, user: User, result: dict) -> str:
    """Scan-a history-la save pannum. Phishing/suspicious na alert-um create pannum."""
    scan_id = uuid.uuid4().hex
    db.add(
        ScanHistory(
            scan_id=scan_id,
            user_id=user.id,
            url=strip_query(result["url"])[:2048],
            host=result["host"][:255],
            verdict=result["verdict"],
            risk_score=result["risk_score"],
            reason=result["reason"][:100],
            model_name=result["model_name"][:50],
        )
    )

    if result["verdict"] == "phishing":
        score = float(result.get("risk_score") or 0.0)
        is_emergency = bool(result.get("threat_feed_match")) or score >= 0.90
        db.add(
            Alert(
                user_id=user.id,
                scan_id=scan_id,
                severity="critical" if is_emergency else "high",
                title=(
                    "EMERGENCY: High-risk phishing threat detected"
                    if is_emergency
                    else "Phishing website detected"
                ),
                message=f"{result['host']} looks like a phishing site. Do not enter any personal information.",
            )
        )
    elif result["verdict"] == "suspicious":
        db.add(
            Alert(
                user_id=user.id,
                scan_id=scan_id,
                severity="medium",
                title="Suspicious website",
                message=f"{result['host']} looks suspicious. Be careful before you continue.",
            )
        )

    db.commit()
    # Counts and threat list update (user ID illama)
    update_aggregates(db, result)
    return scan_id