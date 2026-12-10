from tests.helpers import PHISHING_URL, client, hdr, new_user_token


def test_my_stats_counts_only_own_scans():
    a = new_user_token()
    b = new_user_token()

    client.post("/api/detect", json={"url": "https://www.google.com"}, headers=hdr(a))
    client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(a))
    client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(b))

    mine = client.get("/api/stats/me", headers=hdr(a)).json()
    assert mine["total_scans"] == 2
    assert mine["scans_by_verdict"] == {"legitimate": 1, "suspicious": 0, "phishing": 1}
    assert mine["scans_last_7_days"] == 2
    assert mine["unread_alerts"] == 1

    theirs = client.get("/api/stats/me", headers=hdr(b)).json()
    assert theirs["total_scans"] == 1
    assert theirs["scans_by_verdict"]["phishing"] == 1


def test_new_user_stats_are_zero():
    token = new_user_token()
    s = client.get("/api/stats/me", headers=hdr(token)).json()
    assert s["total_scans"] == 0
    assert s["scans_last_7_days"] == 0
    assert s["unread_alerts"] == 0


def test_stats_requires_login():
    assert client.get("/api/stats/me").status_code == 401
