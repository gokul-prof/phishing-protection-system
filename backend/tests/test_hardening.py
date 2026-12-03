import uuid

from fastapi.testclient import TestClient

from app.core.config import settings
from app.core.rate_limit import limiter
from app.main import app
from tests.helpers import client


def test_login_rate_limit(monkeypatch):
    monkeypatch.setattr(settings, "rate_limit_enabled", True)
    limiter.hits.clear()
    responses = [
        client.post("/api/auth/login", data={"username": "nobody@testuser.com", "password": "x"})
        for _ in range(12)
    ]
    limiter.hits.clear()
    assert [r.status_code for r in responses[:10]] == [401] * 10
    assert responses[10].status_code == 429
    assert "retry-after" in responses[10].headers


def test_register_rate_limit(monkeypatch):
    monkeypatch.setattr(settings, "rate_limit_enabled", True)
    limiter.hits.clear()
    codes = []
    for _ in range(6):
        email = f"rl_{uuid.uuid4().hex[:8]}@testuser.com"
        r = client.post(
            "/api/auth/register",
            json={"email": email, "full_name": "RL User", "password": "StrongPass123"},
        )
        codes.append(r.status_code)
    limiter.hits.clear()
    assert codes[:5] == [201] * 5
    assert codes[5] == 429


def test_validation_error_does_not_echo_input():
    r = client.post(
        "/api/auth/register",
        json={"email": "a@testuser.com", "full_name": "T", "password": "weakpassword"},
    )
    assert r.status_code == 422
    assert "weakpassword" not in r.text


def test_security_headers_and_request_id():
    r = client.get("/api/health")
    assert r.headers["x-content-type-options"] == "nosniff"
    assert r.headers["x-frame-options"] == "DENY"
    assert r.headers["cache-control"] == "no-store"
    assert r.headers["x-request-id"]


def test_unhandled_error_is_generic():
    @app.get("/api/_boom")
    def boom():
        raise RuntimeError("secret internal detail")

    c = TestClient(app, raise_server_exceptions=False)
    r = c.get("/api/_boom")
    assert r.status_code == 500
    assert "secret internal detail" not in r.text
    assert r.json()["detail"] == "Internal server error"