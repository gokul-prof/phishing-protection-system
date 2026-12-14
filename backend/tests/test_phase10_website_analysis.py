import httpx

from app.core.config import settings
from app.services import domain_analyzer
from tests.helpers import client, hdr, new_user_token


def test_deep_website_analysis_escalates_fake_login_indicators(monkeypatch):
    token = new_user_token()
    monkeypatch.setattr(settings, "inspector_service_url", "http://127.0.0.1:8001")
    monkeypatch.setattr(settings, "inspector_token", "")

    class _FakeClient:
        def __init__(self, *args, **kwargs):
            pass

        def __enter__(self):
            return self

        def __exit__(self, *args):
            return False

        def post(self, url, json=None, headers=None):
            assert url == "http://127.0.0.1:8001/inspect"
            assert json["include_page_fetch"] is True
            return httpx.Response(
                200,
                json={
                    "target_host": "portal-portal.example",
                    "pinned_ip": "93.184.216.34",
                    "scheme": "https",
                    "dns": {"a_records": ["93.184.216.34"], "mx_records": [], "has_spf": True, "has_dmarc": True},
                    "ssl": {"available": True, "verified": True, "issuer": "Let's Encrypt"},
                    "domain_age": {"registered_domain": "portal-portal.example", "age_days": 10, "newly_registered": True},
                    "redirects": {"redirect_count": 0, "redirect_chain": []},
                    "page": {
                        "fetched": True,
                        "page_title": "PayPal Security Verification",
                        "form_count": 1,
                        "password_inputs": 1,
                        "hidden_iframes": 1,
                        "cross_domain_form_actions": ["collector-evil.xyz"],
                        "fake_login_likelihood": 85,
                        "indicators": [
                            "Detected 1 password input field(s)",
                            "Form submits to external domain(s): collector-evil.xyz",
                        ],
                        "screenshot_status": "disabled_in_lightweight_passive_mode",
                    },
                },
            )

    monkeypatch.setattr(domain_analyzer.httpx, "Client", _FakeClient)

    r = client.post(
        "/api/analyze/deep",
        json={"url": "https://portal-portal.example/home"},
        headers=hdr(token),
    )
    assert r.status_code == 200
    body = r.json()
    assert body["live_inspection_status"] == "ok"
    assert body["page_analysis"]["fake_login_likelihood"] == 85
    assert body["verdict"] in {"suspicious", "phishing"}
    assert any("external domain" in f.lower() for f in body["risk_factors"])
    assert "external domain" in body["safety_explanation"].lower()
