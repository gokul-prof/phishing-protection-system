"""Passive HTTP fetch (pinned IP, no JS execution) and HTML fake-login/form analysis."""

from __future__ import annotations

import html
import http.client
import os
import re
import ssl
from html.parser import HTMLParser
from typing import Any, Optional
from urllib.parse import urljoin, urlsplit

from app.domain_intel import _PinnedHTTPSConnection
from app.ssrf_guard import SSRFBlockedError, ValidatedTarget, resolve_and_pin_target

MAX_HTML_BYTES = 262_144  # 256 KB strict cap
MAX_REDIRECTS = 3
ENABLE_SANDBOX_SCREENSHOT = os.getenv("ENABLE_SANDBOX_SCREENSHOT", "false").lower() == "true"

BRAND_NAMES = (
    "paypal",
    "microsoft",
    "office 365",
    "google",
    "apple id",
    "amazon",
    "netflix",
    "hdfc",
    "icici",
    "sbi",
    "phonepe",
    "paytm",
    "instagram",
    "facebook",
)

LURE_WORDS = (
    "verify your account",
    "account suspended",
    "urgent action",
    "confirm password",
    "update kyc",
    "unauthorized login",
    "security alert",
    "claim prize",
    "won rs",
    "won ₹",
)


class _PassivePageParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.in_title = False
        self.in_script_or_style = False
        self.title_parts: list[str] = []
        self.text_parts: list[str] = []
        self.forms: list[dict[str, Any]] = []
        self._current_form: Optional[dict[str, Any]] = None
        self.password_inputs = 0
        self.hidden_inputs = 0
        self.hidden_iframes = 0
        self.external_scripts = 0
        self.meta_refresh = False

    def handle_starttag(self, tag: str, attrs: list[tuple[str, Optional[str]]]) -> None:
        tag_l = tag.lower()
        attr_map = {k.lower(): (v or "") for k, v in attrs}

        if tag_l == "title":
            self.in_title = True
        elif tag_l in {"script", "style"}:
            self.in_script_or_style = True

        if tag_l == "form":
            self._current_form = {
                "action": attr_map.get("action", "").strip(),
                "method": (attr_map.get("method", "get") or "get").lower(),
                "has_password": False,
            }
            self.forms.append(self._current_form)

        if tag_l == "input":
            itype = attr_map.get("type", "text").lower()
            if itype == "password":
                self.password_inputs += 1
                if self._current_form is not None:
                    self._current_form["has_password"] = True
            elif itype == "hidden":
                self.hidden_inputs += 1

        if tag_l == "iframe":
            style = attr_map.get("style", "").lower().replace(" ", "")
            w = attr_map.get("width", "").strip()
            h = attr_map.get("height", "").strip()
            if (
                "display:none" in style
                or "visibility:hidden" in style
                or w in {"0", "0px", "1"}
                or h in {"0", "0px", "1"}
            ):
                self.hidden_iframes += 1

        if tag_l == "script" and attr_map.get("src", "").strip().startswith(
            ("http://", "https://", "//")
        ):
            self.external_scripts += 1

        if tag_l == "meta" and attr_map.get("http-equiv", "").lower() == "refresh":
            self.meta_refresh = True

    def handle_endtag(self, tag: str) -> None:
        tag_l = tag.lower()
        if tag_l == "title":
            self.in_title = False
        elif tag_l in {"script", "style"}:
            self.in_script_or_style = False
        elif tag_l == "form":
            self._current_form = None

    def handle_data(self, data: str) -> None:
        cleaned = " ".join(data.split())
        if not cleaned:
            return
        if self.in_title:
            self.title_parts.append(cleaned)
        elif not self.in_script_or_style and len(self.text_parts) < 120:
            self.text_parts.append(cleaned[:250])


def _fetch_single_hop(
    target: ValidatedTarget, timeout: float = 4.0
) -> tuple[int, dict[str, str], bytes]:
    ssl_ctx = ssl.create_default_context()
    if target.scheme == "https":
        conn: http.client.HTTPConnection = _PinnedHTTPSConnection(
            target.pinned_ip,
            target.host,
            target.port,
            timeout=timeout,
            context=ssl_ctx,
        )
    else:
        conn = http.client.HTTPConnection(target.pinned_ip, port=target.port, timeout=timeout)

    headers = {
        "Host": target.host,
        "User-Agent": "PhishGuard-Isolated-Inspector/1.0 (+passive-html-only)",
        "Accept": "text/html,application/xhtml+xml;q=0.9,*/*;q=0.5",
        "Accept-Encoding": "identity",
        "Connection": "close",
    }
    try:
        conn.request("GET", target.path_and_query, headers=headers)
        resp = conn.getresponse()
        resp_headers = {k.lower(): v for k, v in resp.getheaders()}
        body = resp.read(MAX_HTML_BYTES + 1)
        return resp.status, resp_headers, body[:MAX_HTML_BYTES]
    finally:
        conn.close()


def fetch_page_with_safe_redirects(
    start_url: str,
    fetcher=_fetch_single_hop,
    resolver=None,
) -> dict[str, Any]:
    """Fetch passive HTML across up to MAX_REDIRECTS hops, validating SSRF on every hop."""
    current_url = start_url
    redirect_chain: list[str] = []

    for hop in range(MAX_REDIRECTS + 1):
        target = (
            resolve_and_pin_target(current_url, resolver=resolver)
            if resolver is not None
            else resolve_and_pin_target(current_url)
        )
        status, headers, body = fetcher(target)
        location = headers.get("location")
        if status in {301, 302, 303, 307, 308} and location:
            if hop >= MAX_REDIRECTS:
                return {
                    "fetched": False,
                    "error": "Exceeded maximum safe redirect hops",
                    "redirect_chain": redirect_chain,
                    "final_url": current_url,
                }
            next_url = urljoin(target.url, location.strip())
            redirect_chain.append(next_url)
            current_url = next_url
            continue

        content_type = headers.get("content-type", "")
        looks_html = "html" in content_type.lower() or "<html" in body[:500].decode(
            "latin1", errors="ignore"
        ).lower()
        text = body.decode("utf-8", errors="replace") if looks_html else ""
        return {
            "fetched": True,
            "status_code": status,
            "final_url": target.url,
            "final_host": target.host,
            "https_final": target.scheme == "https",
            "redirect_chain": redirect_chain,
            "content_type": content_type,
            "html": text,
        }

    return {
        "fetched": False,
        "error": "Redirect loop stopped",
        "redirect_chain": redirect_chain,
        "final_url": current_url,
    }


def analyze_html_indicators(
    raw_html: str, final_host: str, https_final: bool
) -> dict[str, Any]:
    """Extract fake-login, suspicious-form, hidden DOM, and brand indicators without executing JS."""
    parser = _PassivePageParser()
    parser.feed(raw_html)
    parser.close()

    title = html.unescape(" ".join(parser.title_parts))[:180].strip()
    visible_text = " ".join(parser.text_parts)
    combined_low = f"{title} {visible_text}".lower()

    cross_domain_form_actions: list[str] = []
    insecure_form_actions: list[str] = []
    for form in parser.forms:
        action = form["action"]
        if not action:
            continue
        parsed_action = urlsplit(action)
        if parsed_action.scheme == "http":
            insecure_form_actions.append(action[:160])
        action_host = (parsed_action.hostname or "").lower()
        if (
            action_host
            and action_host != final_host
            and not action_host.endswith(f".{final_host}")
        ):
            cross_domain_form_actions.append(action_host)

    brands_mentioned = [b for b in BRAND_NAMES if b in combined_low]
    brand_mismatch = any(b.replace(" ", "") not in final_host for b in brands_mentioned)
    lure_hits = [w for w in LURE_WORDS if w in combined_low]
    js_redirect_hint = bool(
        re.search(r"window\.location(?:\.href|\.replace)?\s*=", raw_html, re.IGNORECASE)
    )

    fake_login_score = 0
    reasons: list[str] = []
    if parser.password_inputs > 0:
        fake_login_score += 20
        reasons.append(f"Detected {parser.password_inputs} password input field(s)")
    if parser.password_inputs > 0 and not https_final:
        fake_login_score += 35
        reasons.append("Password login form served over unencrypted HTTP")
    if cross_domain_form_actions:
        fake_login_score += 35
        reasons.append(
            f"Form submits to external domain(s): {', '.join(cross_domain_form_actions[:3])}"
        )
    if insecure_form_actions:
        fake_login_score += 20
        reasons.append("Form action submits over plain HTTP")
    if brand_mismatch and (parser.password_inputs > 0 or lure_hits):
        fake_login_score += 25
        reasons.append(
            f"Page references brand(s) ({', '.join(brands_mentioned[:3])}) not matching domain '{final_host}'"
        )
    if parser.hidden_iframes > 0:
        fake_login_score += 15
        reasons.append(f"Contains {parser.hidden_iframes} hidden iframe element(s)")
    if parser.meta_refresh or js_redirect_hint:
        fake_login_score += 15
        reasons.append("Contains client-side automatic redirect directive")
    if lure_hits:
        fake_login_score += 15
        reasons.append(f"Urgency/credential lure phrasing detected ({', '.join(lure_hits[:3])})")

    return {
        "page_title": title or None,
        "form_count": len(parser.forms),
        "password_inputs": parser.password_inputs,
        "hidden_inputs": parser.hidden_inputs,
        "hidden_iframes": parser.hidden_iframes,
        "external_scripts": parser.external_scripts,
        "meta_refresh": parser.meta_refresh,
        "js_redirect_hint": js_redirect_hint,
        "cross_domain_form_actions": cross_domain_form_actions[:5],
        "insecure_form_actions": insecure_form_actions[:5],
        "brands_mentioned": brands_mentioned[:5],
        "lure_hits": lure_hits[:5],
        "fake_login_likelihood": min(100, fake_login_score),
        "indicators": reasons,
        "screenshot_status": (
            "sandbox_headless_configured"
            if ENABLE_SANDBOX_SCREENSHOT
            else "disabled_in_lightweight_passive_mode"
        ),
    }
