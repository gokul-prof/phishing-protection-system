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