"""Isolated restricted domain & redirect inspection microservice (Phase 10A)."""

from __future__ import annotations

import os
from typing import Optional

from fastapi import Depends, FastAPI, Header, HTTPException
from pydantic import BaseModel, Field

from app.domain_intel import (
    check_redirect_chain,
    inspect_dns_records,
    inspect_ssl_certificate,
    lookup_domain_age_rdap,
)
from app.page_analyzer import (
    ENABLE_SANDBOX_SCREENSHOT,
    analyze_html_indicators,
    fetch_page_with_safe_redirects,
)
from app.ssrf_guard import SSRFBlockedError, resolve_and_pin_target

INSPECTOR_TOKEN = os.getenv("INSPECTOR_TOKEN", "").strip()

app = FastAPI(
    title="PhishGuard Isolated Domain & Website Inspector",
    version="1.0.0",
    description="SSRF-hardened isolated worker for DNS, TLS, RDAP, redirect, and passive HTML analysis.",
)


class InspectDomainRequest(BaseModel):
    url: str = Field(min_length=3, max_length=2048)
    include_page_fetch: bool = False


def _verify_token(x_inspector_token: Optional[str] = Header(default=None)) -> None:
    if INSPECTOR_TOKEN and x_inspector_token != INSPECTOR_TOKEN:
        raise HTTPException(status_code=401, detail="Invalid inspector token")


@app.get("/health")
def health():
    return {
        "status": "success",
        "service": "isolated-domain-inspector",
        "sandbox_screenshot_enabled": ENABLE_SANDBOX_SCREENSHOT,
    }


def _run_inspection(url: str, include_page_fetch: bool) -> dict:
    try:
        target = resolve_and_pin_target(url)
    except SSRFBlockedError as exc:
        raise HTTPException(status_code=400, detail=str(exc))

    dns_info = inspect_dns_records(target.host)
    ssl_info = inspect_ssl_certificate(target)
    domain_age = lookup_domain_age_rdap(target.host)

    try:
        redirects = check_redirect_chain(target.url)
    except SSRFBlockedError as exc:
        redirects = {"blocked_redirect_reason": str(exc), "redirect_chain": []}
    except Exception as exc:
        redirects = {"error": f"Redirect check error: {type(exc).__name__}", "redirect_chain": []}

    page_info: Optional[dict] = None
    if include_page_fetch:
        page_info = {
            "fetched": False,
            "redirect_chain": [],
            "indicators": [],
            "screenshot_status": (
                "sandbox_headless_configured"
                if ENABLE_SANDBOX_SCREENSHOT
                else "disabled_in_lightweight_passive_mode"
            ),
        }
        try:
            fetched = fetch_page_with_safe_redirects(target.url)
            if fetched.get("fetched") and fetched.get("html"):
                parsed = analyze_html_indicators(
                    fetched["html"],
                    final_host=fetched["final_host"],
                    https_final=bool(fetched["https_final"]),
                )
                page_info = {
                    "fetched": True,
                    "status_code": fetched.get("status_code"),
                    "final_url": fetched.get("final_url"),
                    "final_host": fetched.get("final_host"),
                    "https_final": fetched.get("https_final"),
                    "redirect_chain": fetched.get("redirect_chain", []),
                    **parsed,
                }
            else:
                page_info.update(
                    {
                        "fetched": bool(fetched.get("fetched")),
                        "status_code": fetched.get("status_code"),
                        "final_url": fetched.get("final_url"),
                        "https_final": fetched.get("https_final"),
                        "redirect_chain": fetched.get("redirect_chain", []),
                        "error": fetched.get("error"),
                    }
                )
        except SSRFBlockedError as exc:
            page_info["blocked_redirect_reason"] = str(exc)
        except Exception as exc:
            page_info["error"] = f"Fetch error: {type(exc).__name__}"

    return {
        "target_host": target.host,
        "pinned_ip": target.pinned_ip,
        "scheme": target.scheme,
        "dns": dns_info,
        "ssl": ssl_info,
        "domain_age": domain_age,
        "redirects": redirects,
        "page": page_info,
    }


@app.post("/inspect-domain", dependencies=[Depends(_verify_token)])
def inspect_domain(payload: InspectDomainRequest):
    return _run_inspection(payload.url, include_page_fetch=payload.include_page_fetch)


@app.post("/inspect", dependencies=[Depends(_verify_token)])
def inspect_website(payload: InspectDomainRequest):
    return _run_inspection(payload.url, include_page_fetch=True)
