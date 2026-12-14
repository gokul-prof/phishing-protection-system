"""Email and SMS link extraction + social-engineering phishing triage."""

from __future__ import annotations

import re
from typing import Any, Optional

from sqlalchemy.orm import Session

from app.models.user import User
from app.services.override_service import apply_overrides
from app.services.prediction_service import InvalidURLError, PredictionService
from app.services.scan_service import find_previous_scan, record_scan

_URL_RE = re.compile(
    r"(?i)\b((?:https?://|www\.)[^\s<>\"'\]\)]+|(?:[a-z0-9-]+\.)+(?:com|org|net|in|co|xyz|top|buzz|info|online|site|club|live|pw|cc|io|app|dev)(?:/[^\s<>\"'\]\)]*)?)"
)

_SOCIAL_CUES = (
    ("otp", "Requests OTP / verification code"),
    ("kyc", "Claims urgent KYC / compliance update"),
    ("suspended", "Threatens account suspension"),
    ("blocked", "Threatens card or bank account block"),
    ("verify immediately", "Uses high-pressure verification urgency"),
    ("urgent", "Uses urgent action pressure"),
    ("won", "Prize / lottery reward lure"),
    ("prize", "Prize / lottery reward lure"),
    ("claim", "Reward claim lure"),
    ("password", "Requests password confirmation"),
    ("refund", "Unexpected refund / payment lure"),
)


def extract_candidate_urls(text: str, limit: int = 15) -> list[str]:
    found: list[str] = []
    seen: set[str] = set()
    for match in _URL_RE.findall(text):
        cleaned = match.rstrip(".,;:!?)\"'")
        key = cleaned.lower()
        if cleaned and key not in seen:
            seen.add(key)
            found.append(cleaned)
        if len(found) >= limit:
            break
    return found


def analyze_message_links(
    db: Session,
    service: PredictionService,
    channel: str,
    text: str,
    user: Optional[User],
) -> dict[str, Any]:
    urls = extract_candidate_urls(text)
    low = text.lower()
    cues: list[str] = []
    for kw, label in _SOCIAL_CUES:
        if kw in low and label not in cues:
            cues.append(label)

    rank = {"legitimate": 0, "suspicious": 1, "phishing": 2}
    overall_verdict = "legitimate"
    emergency = False
    links: list[dict[str, Any]] = []

    for u in urls:
        try:
            pred = apply_overrides(db, service.predict(u))
            is_dup = False
            scan_id = None
            if user is not None:
                is_dup = find_previous_scan(db, user, pred["url"]) is not None
                scan_id = record_scan(db, user, pred)

            verdict = pred["verdict"]
            score = float(pred.get("risk_score") or 0.0)
            if rank[verdict] > rank[overall_verdict]:
                overall_verdict = verdict
            if verdict == "phishing" and (score >= 0.90 or bool(pred.get("threat_feed_match"))):
                emergency = True

            links.append(
                {
                    "url": pred["url"],
                    "host": pred["host"],
                    "verdict": verdict,
                    "risk_score": pred["risk_score"],
                    "reason": pred["reason"],
                    "scan_id": scan_id,
                    "is_duplicate": is_dup,
                }
            )
        except InvalidURLError as exc:
            links.append(
                {
                    "url": u,
                    "reason": "Invalid URL format",
                    "error": str(exc),
                }
            )

    if overall_verdict == "legitimate" and cues and urls:
        overall_verdict = "suspicious"

    if overall_verdict == "phishing":
        explanation = f"Detected dangerous phishing link inside {channel.upper()} message. Do not tap or share credentials."
        voice_text = f"Emergency warning! The {channel} message contains a phishing link. Do not open it."
        multi = {
            "en": explanation,
            "ta": f"அபாயம்: இந்த {channel.upper()} செய்தியில் மோசடி இணைப்பு உள்ளது. கிளிக் செய்ய வேண்டாம்.",
            "tanglish": f"ABAYAM: Indha {channel.upper()} message-la phishing link irukku! Click pannaadheenga, OTP/PIN share pannaadheenga.",
        }
    elif overall_verdict == "suspicious":
        explanation = f"Suspicious link or social-engineering cues found in {channel.upper()} message. Verify via official app."
        voice_text = f"Caution! This {channel} message shows suspicious phishing cues."
        multi = {
            "en": explanation,
            "ta": f"எச்சரிக்கை: இந்த {channel.upper()} செய்தி சந்தேகமாக உள்ளது. அதிகாரப்பூர்வ செயலி மூலம் சரிபார்க்கவும்.",
            "tanglish": f"ECHCHARIKKAI: Indha {channel.upper()} message sandhegama irukku. Official app open panni check pannunga.",
        }
    elif not urls:
        explanation = (
            f"No links found in this {channel.upper()} text."
            + (f" However, urgency cues were detected ({', '.join(cues[:2])})." if cues else "")
        )
        voice_text = None
        multi = {
            "en": explanation,
            "ta": f"இந்த {channel.upper()} உரையில் இணைப்புகள் இல்லை.",
            "tanglish": f"Indha {channel.upper()} text-la link edhum illa.",
        }
    else:
        explanation = f"Checked {len(urls)} link(s) from {channel.upper()} text; no phishing URL patterns matched."
        voice_text = None
        multi = {
            "en": explanation,
            "ta": f"{len(urls)} இணைப்பு(கள்) சரிபார்க்கப்பட்டன; அபாய அறிகுறிகள் இல்லை.",
            "tanglish": f"{len(urls)} link check panniyachu; phishing sign edhum theriyala.",
        }

    return {
        "channel": channel,
        "extracted_urls_count": len(urls),
        "overall_verdict": overall_verdict,
        "emergency_alert": emergency,
        "social_engineering_cues": cues,
        "links": links,
        "safety_explanation": explanation,
        "multilingual_summary": multi,
        "voice_alert_text": voice_text,
    }
