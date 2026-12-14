import httpx

from app.core.config import settings
from app.services import domain_analyzer
from tests.helpers import PHISHING_URL, client, hdr, make_admin_token, new_user_token


def test_domain_analysis_static_signals_and_blocklist():
    token = new_user_token()
    admin = make_admin_token()

    # Add a host to threat_database via admin endpoint
    client.post(
        "/api/admin/threats",
        json={"host": "blocklist-test-10a.xyz", "source": "admin", "status": "active"},
        headers=hdr(admin),
    )

    r = client.post(
        "/api/analyze/domain",
        json={"url": "http://198.51.100.12/login/verify?next=http://evil.xyz", "include_live_inspection": False},
        headers=hdr(token),
    )
    assert r.status_code == 200
    body = r.json()
    assert body["https_submitted"] is False
    assert body["url_signals"]["has_ip_host"] is True
    assert body["url_signals"]["has_redirect_indicator"] is True
    assert "login" in body["url_signals"]["suspicious_keywords"]
    assert body["live_inspection_status"] == "skipped"
    assert "en" in body["multilingual_summary"] and "tanglish" in body["multilingual_summary"]

    # Blocklist check on added threat host
    blk = client.post(
        "/api/analyze/domain",
        json={"url": "https://blocklist-test-10a.xyz/auth", "include_live_inspection": False},
        headers=hdr(token),
    )
    assert blk.status_code == 200
    assert blk.json()["blocklist_match"]["matched"] is True

    # Trusted allowlist reputation
    safe = client.post(
        "/api/analyze/domain",
        json={"url": "https://www.google.com", "include_live_inspection": False},
        headers=hdr(token),
    )
    assert safe.status_code == 200
    assert safe.json()["reputation"]["in_allowlist"] is True
    assert safe.json()["reputation"]["trust_tier"] == "trusted_popular_domain"


def test_domain_analysis_delegates_to_isolated_worker(monkeypatch):
    token = new_user_token()
    monkeypatch.setattr(settings, "inspector_service_url", "http://127.0.0.1:8001")
    monkeypatch.setattr(settings, "inspector_token", "worker-secret-10a")

    class _FakeClient:
        def __init__(self, *args, **kwargs):
            pass

        def __enter__(self):
            return self

        def __exit__(self, *args):
            return False

        def post(self, url, json=None, headers=None):
            assert url == "http://127.0.0.1:8001/inspect-domain"
            assert headers["X-Inspector-Token"] == "worker-secret-10a"
            return httpx.Response(
                200,
                json={
                    "target_host": "paypal-secure-login.verify-account-update.xyz",
                    "pinned_ip": "203.0.113.55",
                    "scheme": "http",
                    "dns": {"a_records": ["203.0.113.55"], "mx_records": [], "has_spf": False, "has_dmarc": False},
                    "ssl": {"available": False, "verified": False, "error": "plain http"},
                    "domain_age": {"registered_domain": "verify-account-update.xyz", "age_days": 4, "newly_registered": True},
                    "redirects": {"redirect_count": 1, "redirect_chain": ["https://verify-account-update.xyz/step2"]},
                },
            )

    monkeypatch.setattr(domain_analyzer.httpx, "Client", _FakeClient)

    r = client.post(
        "/api/analyze/domain",
        json={"url": PHISHING_URL, "include_live_inspection": True},
        headers=hdr(token),
    )
    assert r.status_code == 200
    body = r.json()
    assert body["live_inspection_status"] == "ok"
    assert body["domain_age"]["newly_registered"] is True
    assert body["redirects"]["redirect_count"] == 1
    assert any("Newly registered domain" in f for f in body["risk_factors"])
