from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health():
    r = client.get("/api/health")
    assert r.status_code == 200
    assert r.json() == {
        "status": "success",
        "message": "Phishing Protection API is running",
        "version": "1.0.0",
    }
