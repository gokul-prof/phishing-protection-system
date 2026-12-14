"""SSL certificate metadata, DNS records, RDAP domain age, and safe redirect checking."""

from __future__ import annotations

import http.client
import socket
import ssl
from datetime import datetime, timezone
from typing import Any, Optional
from urllib.parse import urljoin

import dns.resolver
import httpx

from app.ssrf_guard import SSRFBlockedError, ValidatedTarget, resolve_and_pin_target

MAX_REDIRECTS = 3

_COMMON_SECOND_LEVEL_TLDS = {
    "co.uk",
    "org.uk",
    "ac.uk",
    "co.in",
    "net.in",
    "org.in",
    "com.au",
    "net.au",
    "co.jp",
    "com.br",
}


def extract_registered_domain(host: str) -> str:
    parts = [p for p in host.lower().strip(".").split(".") if p]
    if len(parts) <= 2:
        return ".".join(parts)
    tail2 = ".".join(parts[-2:])
    if tail2 in _COMMON_SECOND_LEVEL_TLDS and len(parts) >= 3:
        return ".".join(parts[-3:])
    return tail2


def inspect_ssl_certificate(target: ValidatedTarget, timeout: float = 3.5) -> dict[str, Any]:
    """Connect directly to pinned_ip with SNI=host to inspect certificate metadata safely."""
    host = target.host
    try:
        ssl_target = (
            target if target.port == 443 else resolve_and_pin_target(f"https://{host}/")
        )
    except SSRFBlockedError as exc:
        return {"available": False, "verified": False, "error": str(exc)}

    ctx = ssl.create_default_context()
    try:
        family = socket.AF_INET6 if ":" in ssl_target.pinned_ip else socket.AF_INET
        with socket.socket(family, socket.SOCK_STREAM) as raw_sock:
            raw_sock.settimeout(timeout)
            raw_sock.connect((ssl_target.pinned_ip, 443))
            with ctx.wrap_socket(raw_sock, server_hostname=host) as tls_sock:
                cert = tls_sock.getpeercert()
                tls_version = tls_sock.version()
    except ssl.SSLCertVerificationError as exc:
        return {
            "available": True,
            "verified": False,
            "error": f"Certificate verification failed: {exc.reason}",
        }
    except OSError as exc:
        return {"available": False, "verified": False, "error": str(exc)}

    if not cert:
        return {"available": False, "verified": False, "error": "No peer certificate presented"}

    def _flatten_rdn(rdn_seq) -> dict[str, str]:
        out: dict[str, str] = {}
        for item in rdn_seq:
            for k, v in item:
                out[k] = v
        return out

    subject = _flatten_rdn(cert.get("subject", ()))
    issuer = _flatten_rdn(cert.get("issuer", ()))
    not_before = cert.get("notBefore")
    not_after = cert.get("notAfter")

    days_remaining: Optional[int] = None
    is_expired = False
    if not_after:
        try:
            exp_dt = datetime.strptime(not_after, "%b %d %H:%M:%S %Y %Z").replace(
                tzinfo=timezone.utc
            )
            delta = exp_dt - datetime.now(timezone.utc)
            days_remaining = delta.days
            is_expired = delta.total_seconds() < 0
        except ValueError:
            pass

    san_list = [val for typ, val in cert.get("subjectAltName", ()) if typ == "DNS"]
    return {
        "available": True,
        "verified": not is_expired,
        "tls_version": tls_version,
        "subject_cn": subject.get("commonName"),
        "issuer": issuer.get("organizationName") or issuer.get("commonName"),
        "not_before": not_before,
        "not_after": not_after,
        "days_remaining": days_remaining,
        "is_expired": is_expired,
        "san_count": len(san_list),
    }


def inspect_dns_records(host: str, timeout: float = 2.5) -> dict[str, Any]:
    """Query public DNS record types safely via dnspython."""
    resolver = dns.resolver.Resolver(configure=True)
    resolver.lifetime = timeout
    resolver.timeout = timeout

    records: dict[str, list[str]] = {"A": [], "AAAA": [], "MX": [], "NS": [], "TXT": []}
    for rtype in ("A", "AAAA", "MX", "NS", "TXT"):
        try:
            answers = resolver.resolve(host, rtype, raise_on_no_answer=False)
            if answers.rrset:
                records[rtype] = [str(r).strip('"')[:160] for r in answers[:6]]
        except Exception:
            continue

    txt_joined = " ".join(records["TXT"]).lower()
    has_spf = "v=spf1" in txt_joined
    has_dmarc = False
    try:
        dmarc_ans = resolver.resolve(
            f"_dmarc.{extract_registered_domain(host)}", "TXT", raise_on_no_answer=False
        )
        if dmarc_ans.rrset:
            has_dmarc = any("v=dmarc1" in str(r).lower() for r in dmarc_ans)
    except Exception:
        has_dmarc = False

    return {
        "a_records": records["A"],
        "aaaa_records": records["AAAA"],
        "mx_records": records["MX"],
        "ns_records": records["NS"],
        "has_spf": has_spf,
        "has_dmarc": has_dmarc,
    }


def lookup_domain_age_rdap(host: str, timeout: float = 3.0) -> dict[str, Any]:
    """Lookup domain registration age via public RDAP JSON (no paid API required)."""
    reg_domain = extract_registered_domain(host)
    if not reg_domain or "." not in reg_domain:
        return {"registered_domain": host, "status": "unavailable", "age_days": None}

    rdap_url = f"https://rdap.org/domain/{reg_domain}"
    try:
        resolve_and_pin_target(rdap_url)
        with httpx.Client(timeout=timeout, follow_redirects=True, max_redirects=2) as client:
            resp = client.get(rdap_url, headers={"Accept": "application/rdap+json, application/json"})
        if resp.status_code != 200:
            return {
                "registered_domain": reg_domain,
                "status": f"http_{resp.status_code}",
                "age_days": None,
            }
        data = resp.json()
    except Exception as exc:
        return {
            "registered_domain": reg_domain,
            "status": "unavailable",
            "error": str(exc)[:120],
            "age_days": None,
        }

    created_iso: Optional[str] = None
    for event in data.get("events", []):
        if event.get("eventAction") in {"registration", "created"} and event.get("eventDate"):
            created_iso = str(event["eventDate"])
            break

    age_days: Optional[int] = None
    if created_iso:
        try:
            normalized = created_iso.replace("Z", "+00:00")
            created_dt = datetime.fromisoformat(normalized)
            if created_dt.tzinfo is None:
                created_dt = created_dt.replace(tzinfo=timezone.utc)
            age_days = max(0, (datetime.now(timezone.utc) - created_dt).days)
        except ValueError:
            age_days = None

    return {
        "registered_domain": reg_domain,
        "status": "ok" if age_days is not None else "date_missing",
        "registered_at": created_iso,
        "age_days": age_days,
        "newly_registered": bool(age_days is not None and age_days < 30),
    }


class _PinnedHTTPSConnection(http.client.HTTPSConnection):
    def __init__(self, pinned_ip: str, sni_host: str, port: int, timeout: float, context: ssl.SSLContext) -> None:
        super().__init__(pinned_ip, port=port, timeout=timeout, context=context)
        self._sni_host = sni_host

    def connect(self) -> None:
        sock = self._create_connection((self.host, self.port), self.timeout, self.source_address)
        if self._tunnel_host:
            self.sock = sock
            self._tunnel()
        self.sock = self._context.wrap_socket(sock, server_hostname=self._sni_host)


def _head_or_get_hop(target: ValidatedTarget, timeout: float = 3.5) -> tuple[int, dict[str, str]]:
    if target.scheme == "https":
        conn: http.client.HTTPConnection = _PinnedHTTPSConnection(
            target.pinned_ip,
            target.host,
            target.port,
            timeout=timeout,
            context=ssl.create_default_context(),
        )
    else:
        conn = http.client.HTTPConnection(target.pinned_ip, port=target.port, timeout=timeout)

    headers = {
        "Host": target.host,
        "User-Agent": "PhishGuard-Isolated-Inspector/1.0",
        "Connection": "close",
    }
    try:
        conn.request("HEAD", target.path_and_query, headers=headers)
        resp = conn.getresponse()
        return resp.status, {k.lower(): v for k, v in resp.getheaders()}
    finally:
        conn.close()


def check_redirect_chain(start_url: str, probe=_head_or_get_hop, resolver=None) -> dict[str, Any]:
    """Trace redirects up to MAX_REDIRECTS, validating SSRF & DNS pinning on every hop."""
    current = start_url
    chain: list[str] = []

    for hop in range(MAX_REDIRECTS + 1):
        target = (
            resolve_and_pin_target(current, resolver=resolver)
            if resolver is not None
            else resolve_and_pin_target(current)
        )
        status, headers = probe(target)
        loc = headers.get("location")
        if status in {301, 302, 303, 307, 308} and loc:
            if hop >= MAX_REDIRECTS:
                return {
                    "redirect_count": len(chain),
                    "redirect_chain": chain,
                    "final_url": current,
                    "final_host": target.host,
                    "https_final": target.scheme == "https",
                    "truncated": True,
                }
            nxt = urljoin(target.url, loc.strip())
            chain.append(nxt)
            current = nxt
            continue

        return {
            "redirect_count": len(chain),
            "redirect_chain": chain,
            "final_url": target.url,
            "final_host": target.host,
            "https_final": target.scheme == "https",
            "status_code": status,
            "truncated": False,
        }

    return {"redirect_count": len(chain), "redirect_chain": chain, "truncated": True}
