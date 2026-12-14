"""Real-time threat intelligence feed parsing, validation, deduplication, and DB sync."""

from __future__ import annotations

import csv
import io
import ipaddress
import json
from typing import Iterable, Literal, Optional

import httpx
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.ml.url_features import get_host, normalize
from app.models.threat_entry import ThreatEntry
from app.models.threat_feed_run import ThreatFeedRun
from app.models.user import utcnow
from app.services.prediction_service import get_prediction_service

MAX_FEED_BYTES = 5 * 1024 * 1024  # 5 MB safety limit
MAX_ENTRIES_PER_SYNC = 2500

_RESERVED_HOSTS = {"localhost", "localhost.localdomain", "example.com", "example.org"}


def _is_valid_public_threat_host(raw: str, allowlist: set[str]) -> Optional[str]:
    text = raw.strip()
    if not text or any(ch.isspace() or ord(ch) < 32 for ch in text):
        return None
    try:
        host = get_host(normalize(text))
    except ValueError:
        return None
    if not host or "." not in host or len(host) > 255:
        return None
    if host in _RESERVED_HOSTS or host.endswith((".local", ".internal", ".localhost", ".invalid")):
        return None
    if host in allowlist:
        return None
    try:
        ip = ipaddress.ip_address(host.strip("[]"))
        if ip.is_private or ip.is_loopback or ip.is_link_local or ip.is_multicast or ip.is_reserved:
            return None
    except ValueError:
        pass
    return host


def parse_feed_payload(
    source: Literal["urlhaus", "phishtank", "custom_list"], raw_text: str
) -> list[str]:
    """Extract candidate URLs/hosts from URLhaus text/CSV, PhishTank JSON/CSV, or newline text."""
    stripped = raw_text.lstrip()
    items: list[str] = []

    if source == "phishtank" and stripped.startswith(("[", "{")):
        try:
            data = json.loads(raw_text)
            rows = data if isinstance(data, list) else data.get("results", [])
            for row in rows[:MAX_ENTRIES_PER_SYNC]:
                if isinstance(row, dict) and row.get("url"):
                    items.append(str(row["url"]))
                elif isinstance(row, str):
                    items.append(row)
            return items
        except ValueError:
            pass

    lines = [
        ln.strip()
        for ln in raw_text.splitlines()
        if ln.strip() and not ln.lstrip().startswith("#")
    ]
    if not lines:
        return []

    if "," in lines[0] and ("url" in lines[0].lower() or "phish_id" in lines[0].lower()):
        reader = csv.DictReader(io.StringIO("\n".join(lines)))
        for row in reader:
            val = row.get("url") or row.get("host") or row.get("domain")
            if val:
                items.append(str(val).strip())
            if len(items) >= MAX_ENTRIES_PER_SYNC:
                break
        return items

    return lines[:MAX_ENTRIES_PER_SYNC]


def _fetch_configured_feed(source: Literal["urlhaus", "phishtank"]) -> str:
    if source == "urlhaus":
        feed_url = settings.urlhaus_feed_url.strip()
        if not feed_url:
            raise ValueError("URLHAUS_FEED_URL is not configured")
        headers = {"User-Agent": "PhishGuard-ThreatIntel/1.0"}
        if settings.urlhaus_auth_key.strip():
            headers["Auth-Key"] = settings.urlhaus_auth_key.strip()
    elif source == "phishtank":
        feed_url = settings.phishtank_feed_url.strip()
        if not feed_url:
            raise ValueError(
                "PHISHTANK_FEED_URL is not configured. Add your registered PhishTank feed URL in backend/.env or provide offline entries."
            )
        headers = {"User-Agent": "PhishGuard-ThreatIntel/1.0"}
    else:
        raise ValueError(f"Unsupported live feed source: {source}")

    if not feed_url.startswith("https://"):
        raise ValueError("Configured threat feed URL must use HTTPS")

    with httpx.Client(timeout=10.0, follow_redirects=False) as client:
        with client.stream("GET", feed_url, headers=headers) as resp:
            if resp.status_code != 200:
                raise RuntimeError(f"Feed returned HTTP {resp.status_code}")
            chunks: list[bytes] = []
            total = 0
            for chunk in resp.iter_bytes():
                total += len(chunk)
                if total > MAX_FEED_BYTES:
                    raise ValueError("Feed exceeds 5 MB safety limit")
                chunks.append(chunk)
    return b"".join(chunks).decode("utf-8", errors="replace")


def sync_threat_feed(
    db: Session,
    source: Literal["urlhaus", "phishtank", "custom_list"],
    entries: Optional[Iterable[str]] = None,
    raw_payload: Optional[str] = None,
    live_fetch: bool = False,
    confidence: float = 0.92,
) -> ThreatFeedRun:
    """Validate, deduplicate, and upsert threat hosts with source attribution & timestamps."""
    started = utcnow()
    run = ThreatFeedRun(source=source, status="running", started_at=started)
    db.add(run)
    db.flush()

    allowlist = get_prediction_service().allowlist
    try:
        candidates: list[str] = []
        if entries is not None:
            candidates.extend(str(e) for e in entries)
        if raw_payload:
            candidates.extend(parse_feed_payload(source, raw_payload))
        if live_fetch and not candidates:
            fetched_text = _fetch_configured_feed(
                source if source != "custom_list" else "urlhaus"
            )
            candidates.extend(parse_feed_payload(source, fetched_text))

        run.fetched_count = len(candidates)
        deduped: list[str] = []
        seen: set[str] = set()
        skipped = 0
        for raw in candidates[:MAX_ENTRIES_PER_SYNC]:
            host = _is_valid_public_threat_host(raw, allowlist)
            if host is None or host in seen:
                skipped += 1
                continue
            seen.add(host)
            deduped.append(host)

        existing_rows = (
            {
                row.host: row
                for row in db.scalars(
                    select(ThreatEntry).where(ThreatEntry.host.in_(deduped))
                ).all()
            }
            if deduped
            else {}
        )

        now = utcnow()
        added = 0
        updated = 0
        for host in deduped:
            existing = existing_rows.get(host)
            if existing is None:
                db.add(
                    ThreatEntry(
                        host=host,
                        source=source if source != "custom_list" else "admin",
                        confidence=confidence,
                        status="active",
                        detections=1,
                        first_seen_at=now,
                        last_seen_at=now,
                    )
                )
                added += 1
            elif existing.status == "false_positive":
                skipped += 1
            else:
                existing.last_seen_at = now
                if source in {"urlhaus", "phishtank"}:
                    existing.source = source
                if existing.confidence is None or confidence > existing.confidence:
                    existing.confidence = confidence
                if existing.status == "expired":
                    existing.status = "active"
                updated += 1

        run.added_count = added
        run.updated_count = updated
        run.skipped_count = skipped
        run.status = "completed"
        run.finished_at = utcnow()
        db.commit()
        db.refresh(run)
        return run
    except Exception as exc:
        run.status = "failed"
        run.error_message = str(exc)[:500]
        run.finished_at = utcnow()
        db.commit()
        db.refresh(run)
        return run
