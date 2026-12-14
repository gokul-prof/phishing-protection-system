import json

from tests.helpers import client, hdr, make_admin_token, new_user_token


def test_urlhaus_feed_sync_dedup_validation_and_live_blocking():
    admin = make_admin_token()
    user = new_user_token()

    raw_feed = "\n".join(
        [
            "# URLhaus comment header",
            "http://evil-urlhaus-10d.example/pay",
            "https://evil-urlhaus-10d.example/duplicate",
            "https://www.google.com/safe-ignored",
            "http://127.0.0.1/local-ignored",
        ]
    )
    sync = client.post(
        "/api/admin/threat-intel/sync",
        json={"source": "urlhaus", "raw_payload": raw_feed, "confidence": 0.96},
        headers=hdr(admin),
    )
    assert sync.status_code == 200
    run = sync.json()
    assert run["status"] == "completed"
    assert run["added_count"] == 1
    assert run["skipped_count"] >= 3

    runs = client.get("/api/admin/threat-intel/runs", headers=hdr(admin))
    assert runs.status_code == 200
    assert runs.json()["total"] >= 1

    # Detection should immediately match curated URLhaus host -> phishing + critical alert
    det = client.post(
        "/api/detect",
        json={"url": "https://evil-urlhaus-10d.example/login"},
        headers=hdr(user),
    )
    assert det.status_code == 200
    assert det.json()["verdict"] == "phishing"
    assert "Threat intelligence match (urlhaus)" in det.json()["reason"]

    alerts = client.get("/api/alerts", headers=hdr(user)).json()["items"]
    assert alerts[0]["severity"] == "critical"


def test_phishtank_json_sync_preserves_false_positive_override():
    admin = make_admin_token()
    user = new_user_token()

    # Mark a host false_positive first
    client.post(
        "/api/admin/threats",
        json={"host": "benign-disputed-10d.example", "source": "admin", "status": "false_positive"},
        headers=hdr(admin),
    )

    pt_json = json.dumps(
        [
            {"phish_id": "101", "url": "https://benign-disputed-10d.example/login"},
            {"phish_id": "102", "url": "https://phishtank-bad-10d.example/verify"},
        ]
    )
    sync = client.post(
        "/api/admin/threat-intel/sync",
        json={"source": "phishtank", "raw_payload": pt_json, "confidence": 0.94},
        headers=hdr(admin),
    )
    assert sync.status_code == 200
    assert sync.json()["added_count"] == 1

    # False positive entry stays legitimate
    safe = client.post(
        "/api/detect",
        json={"url": "https://benign-disputed-10d.example/login"},
        headers=hdr(user),
    )
    assert safe.status_code == 200
    assert safe.json()["verdict"] == "legitimate"
