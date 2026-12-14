"""Phase 10A: URL, Domain, Reputation, Blocklist & Isolated Worker Inspection Service."""

from __future__ import annotations

import logging
from typing import Any, Optional
from urllib.parse import urlsplit

import httpx
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.ml.url_features import KEYWORDS, extract, normalize
from app.models.threat_entry import ThreatEntry
from app.models.user import User
from app.services.override_service import apply_overrides
from app.services.prediction_service import PredictionService
from app.services.scan_service import find_previous_scan, record_scan

logger = logging.getLogger("app.domain_analyzer")

BRAND_TERMS = (
    "paypal",
    "microsoft",
    "google",
    "apple",
    "amazon",
    "hdfc",
    "icici",
    "sbi",
    "phonepe",
    "paytm",
    "netflix",
    "instagram",
)


def _call_isolated_domain_worker(
    url: str, include_page_fetch: bool = False
) -> tuple[str, Optional[dict[str, Any]]]:
    worker_base = settings.inspector_service_url.strip().rstrip("/")
    if not worker_base:
        return "not_configured", None
    if not worker_base.startswith(("http://", "https://")):
        return "invalid_worker_url", None

    headers = {}
    if settings.inspector_token.strip():
        headers["X-Inspector-Token"] = settings.inspector_token.strip()

    endpoint = "/inspect" if include_page_fetch else "/inspect-domain"
    try:
        with httpx.Client(timeout=8.5, follow_redirects=False) as client:
            resp = client.post(
                f"{worker_base}{endpoint}",
                json={"url": url, "include_page_fetch": include_page_fetch},
                headers=headers,
            )
    except Exception as exc:
        logger.warning("Isolated domain inspector unreachable: %s", type(exc).__name__)
        return "worker_unreachable", None

    if resp.status_code == 400:
        try:
            detail = str(resp.json().get("detail", "Blocked by SSRF policy"))
        except Exception:
            detail = "Blocked by SSRF policy"
        return f"blocked_by_worker: {detail}", None

    if resp.status_code != 200:
        return f"worker_http_{resp.status_code}", None

    return "ok", resp.json()


def _multilingual_summary(verdict: str, host: str, risk_factors: list[str]) -> dict[str, str]:
    top = risk_factors[0] if risk_factors else "No critical URL/domain flags."
    if verdict == "phishing":
        return {
            "en": f"DANGER: {host} matched phishing indicators ({top}). Do not open or enter credentials.",
            "ta": f"அபாயம்: {host} மோசடி தளமாக இருக்கலாம் ({top}). கடவுச்சொல் உள்ளிட வேண்டாம்.",
            "tanglish": f"ABAYAM: {host} phishing site maadhiri irukku ({top}). Open pannaadheenga!",
        }
    if verdict == "suspicious":
        return {
            "en": f"WARNING: {host} shows suspicious domain signals ({top}). Verify carefully.",
            "ta": f"எச்சரிக்கை: {host} சந்தேக அறிகுறிகளைக் கொண்டுள்ளது ({top}). கவனமாக சரிபார்க்கவும்.",
            "tanglish": f"ECHCHARIKKAI: {host} konjam sandhegama irukku ({top}). Check pannittu ponga.",
        }
    return {
        "en": f"No dangerous domain flags detected for {host}. Always confirm before signing in.",
        "ta": f"{host} தளத்தில் ஆபத்து அறிகுறிகள் இல்லை; இருப்பினும் எச்சரிக்கையுடன் பயன்படுத்தவும்.",
        "tanglish": f"{host}-la ippo danger sign edhum illa; aana login munnaadi domain check pannunga.",
    }


def analyze_url_and_domain(
    db: Session,
    service: PredictionService,
    url: str,
    user: Optional[User],
    include_live_inspection: bool = True,
    include_page_fetch: bool = False,
) -> dict[str, Any]:
    pred = apply_overrides(db, service.predict(url))
    host = pred["host"]
    norm = normalize(url)
    feats = extract(norm)

    parsed_raw = urlsplit(url if "://" in url else f"http://{url}")
    https_submitted = parsed_raw.scheme.lower() == "https"
    matched_keywords = [kw for kw in KEYWORDS if kw in norm.lower()]
    punycode = "xn--" in host
    brand_hits = [
        b
        for b in BRAND_TERMS
        if b in host and host != f"{b}.com" and not host.endswith(f".{b}.com")
    ]

    threat_row = db.scalar(select(ThreatEntry).where(ThreatEntry.host == host))
    in_allowlist = host in service.allowlist
    is_blocklist_active = bool(threat_row and threat_row.status == "active")

    url_signals = {
        "url_length": feats["url_length"],
        "host_length": feats["host_length"],
        "num_subdomains": feats["num_subdomains"],
        "has_ip_host": bool(feats["has_ip_host"]),
        "has_at_symbol": bool(feats["has_at"]),
        "has_redirect_indicator": bool(feats["has_redirect_indicator"]),
        "punycode_homograph": punycode,
        "suspicious_keywords": matched_keywords,
        "brand_lookalike_terms": brand_hits,
        "entropy_url": round(float(feats["entropy_url"]), 3),
        "entropy_host": round(float(feats["entropy_host"]), 3),
    }

    reputation = {
        "in_allowlist": in_allowlist,
        "trust_tier": (
            "trusted_popular_domain"
            if in_allowlist
            else ("known_threat_host" if is_blocklist_active else "unknown_unverified")
        ),
        "detections_count": threat_row.detections if threat_row else 0,
    }

    blocklist_match = {
        "matched": is_blocklist_active,
        "status": threat_row.status if threat_row else "not_listed",
        "source": threat_row.source if threat_row else None,
        "confidence": threat_row.confidence if threat_row else None,
    }

    risk_factors: list[str] = []
    if not https_submitted:
        risk_factors.append("Submitted URL does not use HTTPS")
    if feats["has_ip_host"]:
        risk_factors.append("Uses raw IP address instead of a domain name")
    if punycode:
        risk_factors.append("Uses Punycode (xn--) internationalized host encoding")
    if feats["has_at"]:
        risk_factors.append("Contains '@' authority obfuscation character")
    if feats["has_redirect_indicator"]:
        risk_factors.append("Contains nested redirect pattern in URL path/query")
    if matched_keywords:
        risk_factors.append(f"Suspicious keywords detected: {', '.join(matched_keywords[:5])}")
    if brand_hits and not in_allowlist:
        risk_factors.append(f"Brand impersonation cue outside root domain: {', '.join(brand_hits)}")
    if is_blocklist_active:
        risk_factors.append(f"Matched active blocklist entry (source: {threat_row.source})")

    live_status = "skipped"
    dns_info = None
    ssl_info = None
    domain_age = None
    redirects = None
    page_info = None

    if include_live_inspection:
        live_status, worker_data = _call_isolated_domain_worker(
            url, include_page_fetch=include_page_fetch
        )
        if worker_data:
            dns_info = worker_data.get("dns")
            ssl_info = worker_data.get("ssl")
            domain_age = worker_data.get("domain_age")
            redirects = worker_data.get("redirects")
            page_info = worker_data.get("page")

            if ssl_info and not ssl_info.get("verified"):
                risk_factors.append(
                    f"SSL certificate unverified ({ssl_info.get('error', 'untrusted')})"
                )
            if domain_age and domain_age.get("newly_registered"):
                risk_factors.append(
                    f"Newly registered domain ({domain_age.get('age_days')} days old)"
                )
            if redirects and redirects.get("blocked_redirect_reason"):
                risk_factors.append(f"Unsafe redirect blocked: {redirects['blocked_redirect_reason']}")
                pred["verdict"] = "phishing"
                pred["reason"] = "Blocked unsafe internal redirect"
                pred["risk_score"] = 0.95
            elif redirects and (redirects.get("redirect_count") or 0) > 0:
                risk_factors.append(f"URL redirects {redirects['redirect_count']} hop(s)")

            if page_info:
                for ind in page_info.get("indicators", []):
                    risk_factors.append(ind)
                if page_info.get("blocked_redirect_reason"):
                    risk_factors.append(
                        f"Page fetch blocked unsafe redirect: {page_info['blocked_redirect_reason']}"
                    )
                    pred["verdict"] = "phishing"
                    pred["reason"] = "Blocked unsafe page redirect"
                    pred["risk_score"] = 0.95
                elif pred["verdict"] == "legitimate" and (
                    (page_info.get("fake_login_likelihood") or 0) >= 60
                    or bool(page_info.get("cross_domain_form_actions"))
                ):
                    pred["verdict"] = "suspicious"
                    pred["reason"] = "Suspicious login/form indicators (isolated website check)"
                    pred["risk_score"] = max(float(pred.get("risk_score") or 0.0), 0.68)

    if not risk_factors and pred["verdict"] != "legitimate":
        risk_factors.append(f"URL pattern scored risky by {pred['model_name']}")

    is_duplicate = False
    previous_scan_id = None
    previous_scanned_at = None
    scan_id = None
    if user is not None:
        prev = find_previous_scan(db, user, pred["url"])
        if prev is not None:
            is_duplicate = True
            previous_scan_id = prev.scan_id
            previous_scanned_at = prev.created_at
        scan_id = record_scan(db, user, pred)

    verdict = pred["verdict"]
    score = float(pred.get("risk_score") or 0.0)
    emergency = verdict == "phishing" and (score >= 0.90 or is_blocklist_active)
    explanation = (
        "; ".join(risk_factors[:4])
        if risk_factors
        else f"No suspicious URL/domain indicators found for {host}."
    )
    voice_text = (
        f"Security warning! {host} is flagged as phishing. Do not open or enter personal details."
        if verdict == "phishing"
        else (
            f"Caution! {host} looks suspicious. Verify carefully before continuing."
            if verdict == "suspicious"
            else None
        )
    )

    return {
        "url": pred["url"],
        "host": host,
        "verdict": verdict,
        "risk_score": pred["risk_score"],
        "reason": pred["reason"],
        "model_name": pred["model_name"],
        "disclaimer": pred["disclaimer"],
        "scan_id": scan_id,
        "is_duplicate": is_duplicate,
        "previous_scan_id": previous_scan_id,
        "previous_scanned_at": previous_scanned_at,
        "emergency_alert": emergency,
        "https_submitted": https_submitted,
        "url_signals": url_signals,
        "reputation": reputation,
        "blocklist_match": blocklist_match,
        "live_inspection_status": live_status,
        "dns": dns_info,
        "ssl": ssl_info,
        "domain_age": domain_age,
        "redirects": redirects,
        "page_analysis": page_info,
        "risk_factors": risk_factors,
        "safety_explanation": explanation,
        "multilingual_summary": _multilingual_summary(verdict, host, risk_factors),
        "voice_alert_text": voice_text,
    }
