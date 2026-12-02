from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_allowlisted_domain_is_legitimate():
    r = client.post("/api/detect", json={"url": "https://www.google.com"})
    assert r.status_code == 200
    assert r.json()["verdict"] == "legitimate"
    assert r.json()["host"] == "google.com"


def test_obvious_phishing_is_flagged():
    r = client.post(
        "/api/detect",
        json={"url": "http://paypal-secure-login.verify-account-update.xyz/signin?id=88123"},
    )
    assert r.status_code == 200
    assert r.json()["verdict"] in ("phishing", "suspicious")


def test_url_with_space_is_rejected():
    r = client.post("/api/detect", json={"url": "not a url"})
    assert r.status_code == 422


def test_empty_url_is_rejected():
    r = client.post("/api/detect", json={"url": ""})
    assert r.status_code == 422