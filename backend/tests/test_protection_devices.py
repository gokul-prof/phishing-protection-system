from tests.helpers import client, hdr, new_user_token


def test_protection_default_disabled():
    token = new_user_token()
    r = client.get("/api/protection/status", headers=hdr(token))
    assert r.status_code == 200
    body = r.json()
    assert body["enabled"] is False
    assert body["device_count"] == 0


def test_enable_and_disable():
    token = new_user_token()
    assert client.post("/api/protection/enable", headers=hdr(token)).json()["enabled"] is True
    assert client.get("/api/protection/status", headers=hdr(token)).json()["enabled"] is True
    assert client.post("/api/protection/disable", headers=hdr(token)).json()["enabled"] is False


def test_protection_requires_login():
    assert client.get("/api/protection/status").status_code == 401
    assert client.post("/api/protection/enable").status_code == 401


def test_register_and_list_device():
    token = new_user_token()
    r = client.post(
        "/api/devices/register",
        json={"name": "Redmi Note 11", "platform": "android", "app_version": "1.0.0", "push_token": "secret-fcm-token"},
        headers=hdr(token),
    )
    assert r.status_code == 201
    body = r.json()
    assert "push_token" not in body
    assert body["platform"] == "android"

    devices = client.get("/api/devices", headers=hdr(token)).json()
    assert len(devices) == 1
    assert devices[0]["device_id"] == body["device_id"]
    assert client.get("/api/protection/status", headers=hdr(token)).json()["device_count"] == 1


def test_invalid_platform_rejected():
    token = new_user_token()
    r = client.post("/api/devices/register", json={"name": "X", "platform": "windows-phone"}, headers=hdr(token))
    assert r.status_code == 422


def test_delete_device_and_isolation():
    owner = new_user_token()
    other = new_user_token()
    device_id = client.post(
        "/api/devices/register", json={"name": "My Phone", "platform": "ios"}, headers=hdr(owner)
    ).json()["device_id"]

    assert client.get("/api/devices", headers=hdr(other)).json() == []
    assert client.delete(f"/api/devices/{device_id}", headers=hdr(other)).status_code == 404
    assert client.delete(f"/api/devices/{device_id}", headers=hdr(owner)).status_code == 204
    assert client.get("/api/devices", headers=hdr(owner)).json() == []


def test_device_limit():
    token = new_user_token()
    for i in range(10):
        r = client.post("/api/devices/register", json={"name": f"d{i}", "platform": "web"}, headers=hdr(token))
        assert r.status_code == 201
    r = client.post("/api/devices/register", json={"name": "d10", "platform": "web"}, headers=hdr(token))
    assert r.status_code == 400


def test_preferences_and_threat_blocklist_sync():
    from app.core.database import SessionLocal
    from app.models.threat_entry import ThreatEntry

    token = new_user_token()
    r = client.patch(
        "/api/protection/preferences",
        json={"block_phishing": False, "notify_suspicious": True},
        headers=hdr(token),
    )
    assert r.status_code == 200
    assert r.json()["block_phishing"] is False
    assert r.json()["notify_suspicious"] is True

    with SessionLocal() as db:
        db.add(ThreatEntry(host="evil-phish.example", source="model_detection", status="active", detections=3))
        db.add(ThreatEntry(host="trusted-bank.example", source="model_detection", status="false_positive", detections=1))
        db.commit()

    sync = client.get("/api/protection/threats", headers=hdr(token))
    assert sync.status_code == 200
    data = sync.json()
    assert "evil-phish.example" in data["blocked_hosts"]
    assert "trusted-bank.example" in data["allowlisted_hosts"]
    assert data["count"] >= 1


def test_sync_protection_events_updates_stats_and_deduplicates():
    import time

    token = new_user_token()
    now_ms = int(time.time() * 1000)

    r1 = client.post(
        "/api/protection/events",
        json={
            "source": "android_vpn",
            "events": [
                {
                    "domain": "phishing-test.invalid",
                    "action": "blocked",
                    "reason": "Matched phishing threat blocklist",
                    "timestamp_ms": now_ms,
                },
                {
                    "domain": "paypal-secure-login-verify.xyz",
                    "action": "warned",
                    "reason": "Possible brand impersonation",
                    "timestamp_ms": now_ms,
                },
            ],
        },
        headers=hdr(token),
    )
    assert r1.status_code == 200
    assert r1.json() == {"recorded": 2, "skipped": 0}

    stats = client.get("/api/stats/me", headers=hdr(token)).json()
    assert stats["total_scans"] == 2
    assert stats["scans_by_verdict"]["phishing"] == 1
    assert stats["scans_by_verdict"]["suspicious"] == 1
    assert stats["scans_last_7_days"] == 2
    assert stats["unread_alerts"] == 2

    # Re-sending the same events within 60s should deduplicate cleanly
    r2 = client.post(
        "/api/protection/events",
        json={
            "source": "android_vpn",
            "events": [
                {
                    "domain": "phishing-test.invalid",
                    "action": "blocked",
                    "reason": "Matched phishing threat blocklist",
                    "timestamp_ms": now_ms + 1000,
                },
            ],
        },
        headers=hdr(token),
    )
    assert r2.status_code == 200
    assert r2.json() == {"recorded": 0, "skipped": 1}

    # Chrome extension source records blocked events cleanly for dashboard/mobile sync
    r3 = client.post(
        "/api/protection/events",
        json={
            "source": "chrome_extension",
            "events": [
                {
                    "domain": "chrome-watched-phish.invalid",
                    "action": "blocked",
                    "reason": "Chrome automatic block",
                    "timestamp_ms": now_ms + 2000,
                },
            ],
        },
        headers=hdr(token),
    )
    assert r3.status_code == 200
    assert r3.json() == {"recorded": 1, "skipped": 0}