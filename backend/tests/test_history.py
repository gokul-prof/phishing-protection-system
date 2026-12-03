from tests.helpers import PHISHING_URL, client, hdr, new_user_token


def test_anonymous_detect_is_not_saved():
    r = client.post("/api/detect", json={"url": "https://www.google.com"})
    assert r.status_code == 200
    assert r.json()["scan_id"] is None


def test_detect_with_bad_token_is_401():
    r = client.post("/api/detect", json={"url": "https://www.google.com"}, headers=hdr("bad.token.value"))
    assert r.status_code == 401


def test_logged_in_detect_saved_and_fetchable():
    token = new_user_token()
    r = client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(token))
    assert r.status_code == 200
    scan_id = r.json()["scan_id"]
    assert scan_id

    g = client.get(f"/api/detect/{scan_id}", headers=hdr(token))
    assert g.status_code == 200
    assert g.json()["host"] == "paypal-secure-login.verify-account-update.xyz"


def test_query_string_not_stored():
    token = new_user_token()
    r = client.post(
        "/api/detect",
        json={"url": "http://evil-login-verify.xyz/path?token=SECRET123#frag"},
        headers=hdr(token),
    )
    scan_id = r.json()["scan_id"]
    item = client.get(f"/api/history/{scan_id}", headers=hdr(token)).json()
    assert "SECRET123" not in item["url"]
    assert "?" not in item["url"] and "#" not in item["url"]


def test_other_user_cannot_see_scan():
    owner = new_user_token()
    other = new_user_token()
    scan_id = client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(owner)).json()["scan_id"]
    assert client.get(f"/api/history/{scan_id}", headers=hdr(other)).status_code == 404
    assert client.delete(f"/api/history/{scan_id}", headers=hdr(other)).status_code == 404


def test_history_list_filter_and_delete():
    token = new_user_token()
    client.post("/api/detect", json={"url": "https://www.google.com"}, headers=hdr(token))
    scan_id = client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(token)).json()["scan_id"]

    page = client.get("/api/history?page_size=1", headers=hdr(token)).json()
    assert page["total"] == 2
    assert len(page["items"]) == 1

    legit = client.get("/api/history?verdict=legitimate", headers=hdr(token)).json()
    assert legit["total"] == 0 or all(i["verdict"] == "legitimate" for i in legit["items"])

    assert client.delete(f"/api/history/{scan_id}", headers=hdr(token)).status_code == 204
    assert client.get(f"/api/history/{scan_id}", headers=hdr(token)).status_code == 404


def test_history_requires_login():
    assert client.get("/api/history").status_code == 401


def test_phishing_creates_alert_and_mark_read():
    token = new_user_token()
    client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(token))

    alerts = client.get("/api/alerts?unread_only=true", headers=hdr(token)).json()
    assert alerts["total"] >= 1
    alert_id = alerts["items"][0]["id"]

    r = client.patch(f"/api/alerts/{alert_id}/read", headers=hdr(token))
    assert r.status_code == 200 and r.json()["is_read"] is True

    after = client.get("/api/alerts?unread_only=true", headers=hdr(token)).json()
    assert after["total"] == 0


def test_other_user_cannot_mark_alert():
    owner = new_user_token()
    other = new_user_token()
    client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(owner))
    alert_id = client.get("/api/alerts", headers=hdr(owner)).json()["items"][0]["id"]
    assert client.patch(f"/api/alerts/{alert_id}/read", headers=hdr(other)).status_code == 404


def test_batch_detect():
    token = new_user_token()
    r = client.post(
        "/api/detect/batch",
        json={"urls": ["https://www.google.com", "nodots"]},
        headers=hdr(token),
    )
    assert r.status_code == 200
    results = r.json()["results"]
    assert results[0]["result"]["verdict"] == "legitimate"
    assert results[1]["error"] is not None


def test_batch_requires_login_and_limits():
    assert client.post("/api/detect/batch", json={"urls": ["https://a.com"]}).status_code == 401
    token = new_user_token()
    too_many = {"urls": [f"https://site{i}.com" for i in range(21)]}
    assert client.post("/api/detect/batch", json=too_many, headers=hdr(token)).status_code == 422
