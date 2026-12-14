from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.threat_entry import ThreatEntry

CURATED_THREAT_SOURCES = {"phishtank", "urlhaus", "admin"}


def apply_overrides(db: Session, result: dict) -> dict:
    """Admin false-positive allowlists take priority; curated active threat feeds block known hosts."""
    row = db.scalar(select(ThreatEntry).where(ThreatEntry.host == result["host"]))
    if row is None:
        return result

    if row.status == "false_positive":
        if result["verdict"] != "legitimate":
            result["verdict"] = "legitimate"
            result["reason"] = "Reviewed by admin: reported safe"
        return result

    if row.status == "active" and row.source in CURATED_THREAT_SOURCES:
        result["verdict"] = "phishing"
        current_score = result.get("risk_score")
        feed_conf = row.confidence if row.confidence is not None else 0.95
        result["risk_score"] = round(max(float(current_score or 0.0), float(feed_conf)), 3)
        result["reason"] = f"Threat intelligence match ({row.source})"
        result["threat_feed_match"] = True
    return result