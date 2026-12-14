from pathlib import Path

import pandas as pd
import pytest
from pydantic import ValidationError

from app.core.config import Settings
from app.services.prediction_service import get_prediction_service
from tests.helpers import client, hdr, new_user_token


def test_sql_injection_inputs_handled_safely():
    token = new_user_token()
    seed = client.post(
        "/api/detect",
        json={"url": "https://safe-history-check.invalid/about"},
        headers=hdr(token),
    )
    assert seed.status_code == 200

    # SQL injection attempt in history search query
    sqli_history = client.get(
        "/api/history",
        params={"q": "' OR '1'='1"},
        headers=hdr(token),
    )
    assert sqli_history.status_code == 200
    assert sqli_history.json()["total"] == 0

    # SQL injection attempt in login form
    sqli_login = client.post(
        "/api/auth/login",
        data={"username": "' OR 1=1 --", "password": "anything"},
    )
    assert sqli_login.status_code == 401


def test_xss_and_security_headers_protection():
    token = new_user_token()
    xss_url = client.post(
        "/api/detect",
        json={"url": "http://example.invalid/<script>alert(1)</script>"},
        headers=hdr(token),
    )
    assert xss_url.status_code in (200, 422)
    assert xss_url.headers.get("x-content-type-options") == "nosniff"
    assert xss_url.headers.get("x-frame-options") == "DENY"

    xss_msg = client.post(
        "/api/analyze/message",
        json={"channel": "sms", "text": "<script>alert(1)</script> check https://safe-example.invalid/ok"},
        headers=hdr(token),
    )
    assert xss_msg.status_code == 200
    assert xss_msg.headers.get("content-type", "").startswith("application/json")


def test_rbac_access_control_and_logout_revocation():
    user_token = new_user_token()
    admin_paths = [
        "/api/admin/users",
        "/api/admin/threats",
        "/api/admin/statistics",
        "/api/admin/model-versions",
        "/api/admin/model-updates/candidates",
        "/api/admin/threat-intel/runs",
    ]
    for path in admin_paths:
        res = client.get(path, headers=hdr(user_token))
        assert res.status_code == 403, f"Expected 403 for {path}, got {res.status_code}"

    # Logout must revoke token immediately
    out = client.post("/api/auth/logout", headers=hdr(user_token))
    assert out.status_code == 200
    after = client.get("/api/auth/profile", headers=hdr(user_token))
    assert after.status_code == 401


def test_ssrf_targets_and_secret_key_constraints():
    token = new_user_token()
    for internal in (
        "http://127.0.0.1:8000/api/health",
        "http://169.254.169.254/latest/meta-data/",
        "http://metadata.local/admin",
    ):
        res = client.post(
            "/api/analyze/deep",
            json={"url": internal, "include_live_inspection": True, "include_page_fetch": True},
            headers=hdr(token),
        )
        assert res.status_code == 200
        assert res.json()["live_inspection_status"] != "ok"

    bad_scheme = client.post(
        "/api/analyze/deep",
        json={"url": "file:///etc/passwd", "include_live_inspection": True, "include_page_fetch": True},
        headers=hdr(token),
    )
    assert bad_scheme.status_code == 422

    # Settings must reject weak JWT secrets under 32 chars
    with pytest.raises(ValidationError):
        Settings(secret_key="too-short-secret", database_url="sqlite:///./x.db")

    # Device registration response never leaks push_token
    dev = client.post(
        "/api/devices/register",
        json={
            "name": "Security Check Device",
            "platform": "android",
            "app_version": "1.0.0",
            "push_token": "secret-fcm-token-xyz",
        },
        headers=hdr(token),
    )
    assert dev.status_code == 201
    assert "secret-fcm-token-xyz" not in dev.text


def test_ml_dataset_leakage_free_and_unknown_url_scoring():
    root = Path(__file__).resolve().parents[2]
    train_csv = root / "ml" / "data" / "features" / "train.csv"
    test_csv = root / "ml" / "data" / "features" / "test.csv"
    assert train_csv.is_file() and test_csv.is_file()

    tr = pd.read_csv(train_csv, usecols=["url", "group"])
    te = pd.read_csv(test_csv, usecols=["url", "group"])
    assert set(tr["group"]) & set(te["group"]) == set()
    assert set(tr["url"]) & set(te["url"]) == set()

    predictor = get_prediction_service()
    safe_res = predictor.predict("https://www.wikipedia.org")
    risky_res = predictor.predict("http://198.51.100.77/paypal-login-verify-update/signin")
    assert safe_res["verdict"] == "legitimate"
    assert risky_res["risk_score"] > safe_res["risk_score"]
    assert "not a guarantee" in risky_res["disclaimer"].lower()
