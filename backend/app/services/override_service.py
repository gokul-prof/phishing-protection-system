from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.threat_entry import ThreatEntry


def apply_overrides(db: Session, result: dict) -> dict:
    """Admin 'safe' nu approve panna host-a legitimate-aa maathum (host exact match)."""
    if result["verdict"] == "legitimate":
        return result
    row = db.scalar(
        select(ThreatEntry).where(
            ThreatEntry.host == result["host"], ThreatEntry.status == "false_positive"
        )
    )
    if row is not None:
        result["verdict"] = "legitimate"
        result["reason"] = "Reviewed by admin: reported safe"
    return result