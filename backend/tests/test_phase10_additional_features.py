from tests.helpers import PHISHING_URL, client, hdr, new_user_token


def test_duplicate_url_detection_and_critical_emergency_alert():
    token = new_user_token()
    other = new_user_token()

    first = client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(token))
    assert first.status_code == 200
    b1 = first.json()
    assert b1["is_duplicate"] is False
    assert b1["previous_scan_id"] is None

    second = client.post("/api/detect", json={"url": PHISHING_URL + "&v=2"}, headers=hdr(token))
    assert second.status_code == 200
    b2 = second.json()
    assert b2["is_duplicate"] is True
    assert b2["previous_scan_id"] == b1["scan_id"]

    third = client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(other))
    assert third.status_code == 200
    assert third.json()["is_duplicate"] is False

    alerts = client.get("/api/alerts", headers=hdr(token)).json()["items"]
    assert len(alerts) >= 1
    assert alerts[0]["severity"] in {"high", "critical"}


def test_email_and_sms_message_link_checker():
    token = new_user_token()
    sms_text = (
        "URGENT: Your KYC is suspended! Verify OTP now at "
        "http://paypal-secure-login.verify-account-update.xyz/kyc?id=1 "
        "or visit https://www.google.com"
    )
    r = client.post(
        "/api/analyze/message",
        json={"channel": "sms", "text": sms_text},
        headers=hdr(token),
    )
    assert r.status_code == 200
    body = r.json()
    assert body["extracted_urls_count"] == 2
    assert body["overall_verdict"] == "phishing"
    assert len(body["social_engineering_cues"]) >= 2
    assert body["voice_alert_text"]
    assert any(link["host"] == "google.com" and link["verdict"] == "legitimate" for link in body["links"])
    assert any(link["verdict"] == "phishing" for link in body["links"])
