import uuid

from sqlalchemy.orm import Session

from app.models.alert import Alert
from app.models.scan_history import ScanHistory
from app.models.user import User
from app.services.aggregate_service import update_aggregates


def strip_query(url: str) -> str:
    """?query and #fragment remove pannum (privacy)."""
    return url.split("#", 1)[0].split("?", 1)[0]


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
        db.add(
            Alert(
                user_id=user.id,
                scan_id=scan_id,
                severity="high",
                title="Phishing website detected",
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