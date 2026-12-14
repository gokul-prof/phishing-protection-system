from tests.helpers import PHISHING_URL, client, hdr, make_admin_token, new_user_token


# ---------- PDF reports ----------
def test_pdf_report_for_own_scan():
    token = new_user_token()
    scan_id = client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(token)).json()["scan_id"]
    r = client.get(f"/api/reports/pdf/{scan_id}", headers=hdr(token))
    assert r.status_code == 200
    assert r.headers["content-type"] == "application/pdf"
    assert r.content.startswith(b"%PDF")
    assert "attachment" in r.headers["content-disposition"]


def test_pdf_handles_markup_characters_in_url():
    token = new_user_token()
    r = client.post(
        "/api/detect",
        json={"url": "http://evil-login-verify.xyz/<b>&x=<i>oops"},
        headers=hdr(token),
    )
    scan_id = r.json()["scan_id"]
    pdf = client.get(f"/api/reports/pdf/{scan_id}", headers=hdr(token))
    assert pdf.status_code == 200
    assert pdf.content.startswith(b"%PDF")


def test_pdf_other_user_and_anonymous_blocked():
    owner = new_user_token()
    other = new_user_token()
    scan_id = client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(owner)).json()["scan_id"]
    assert client.get(f"/api/reports/pdf/{scan_id}", headers=hdr(other)).status_code == 404
    assert client.get(f"/api/reports/pdf/{scan_id}").status_code == 401


# ---------- Admin ----------
def test_admin_endpoints_blocked_for_normal_user_and_anonymous():
    user_token = new_user_token()
    for path in ["/api/admin/users", "/api/admin/threats", "/api/admin/statistics", "/api/admin/model-versions"]:
        assert client.get(path).status_code == 401
        assert client.get(path, headers=hdr(user_token)).status_code == 403


def test_admin_users_list_hides_password_hash():
    admin = make_admin_token()
    r = client.get("/api/admin/users?page_size=5", headers=hdr(admin))
    assert r.status_code == 200
    body = r.json()
    assert body["total"] >= 1
    assert "password" not in r.text
    assert "$2b$" not in r.text  # bcrypt hash prefix


def test_admin_users_search():
    admin = make_admin_token()
    r = client.get("/api/admin/users?q=admin_", headers=hdr(admin))
    assert r.status_code == 200
    assert all("admin_" in u["email"] for u in r.json()["items"])


def test_admin_threats_shows_phishing_host_without_user_info():
    user_token = new_user_token()
    client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(user_token))
    admin = make_admin_token()
    r = client.get("/api/admin/threats?page_size=100", headers=hdr(admin))
    assert r.status_code == 200
    hosts = [t["host"] for t in r.json()["items"]]
    assert "paypal-secure-login.verify-account-update.xyz" in hosts
    assert "user_id" not in r.text and "email" not in r.text


def test_admin_statistics_and_model_versions():
    admin = make_admin_token()
    stats = client.get("/api/admin/statistics", headers=hdr(admin)).json()
    assert stats["total_users"] >= 1
    assert set(stats["scans_by_verdict"]) == {"legitimate", "suspicious", "phishing"}

    versions = client.get("/api/admin/model-versions", headers=hdr(admin)).json()
    assert len(versions) >= 1
    assert versions[0]["model_name"]


def test_admin_user_management_and_self_guard():
    user_token = new_user_token()
    profile = client.get("/api/auth/profile", headers=hdr(user_token)).json()
    admin = make_admin_token()
    admin_profile = client.get("/api/auth/profile", headers=hdr(admin)).json()

    # Non-admin blocked from user updates
    assert (
        client.patch(
            f"/api/admin/users/{profile['id']}",
            json={"is_active": False},
            headers=hdr(user_token),
        ).status_code
        == 403
    )

    # Admin cannot deactivate or demote self
    assert (
        client.patch(
            f"/api/admin/users/{admin_profile['id']}",
            json={"is_active": False},
            headers=hdr(admin),
        ).status_code
        == 400
    )
    assert (
        client.patch(
            f"/api/admin/users/{admin_profile['id']}",
            json={"role": "user"},
            headers=hdr(admin),
        ).status_code
        == 400
    )

    # Disable then re-enable user
    deactivated = client.patch(
        f"/api/admin/users/{profile['id']}",
        json={"is_active": False},
        headers=hdr(admin),
    )
    assert deactivated.status_code == 200
    assert deactivated.json()["is_active"] is False
    assert client.get("/api/auth/profile", headers=hdr(user_token)).status_code == 401

    reactivated = client.patch(
        f"/api/admin/users/{profile['id']}",
        json={"is_active": True},
        headers=hdr(admin),
    )
    assert reactivated.status_code == 200
    assert reactivated.json()["is_active"] is True


def test_admin_threat_management_and_search():
    admin = make_admin_token()
    created = client.post(
        "/api/admin/threats",
        json={
            "host": "https://fake-portal-verify-991.example/login",
            "source": "admin",
            "confidence": 0.96,
            "status": "active",
        },
        headers=hdr(admin),
    )
    assert created.status_code == 201
    host = created.json()["host"]
    assert host == "fake-portal-verify-991.example"

    # Duplicate host conflict
    assert (
        client.post(
            "/api/admin/threats",
            json={"host": host},
            headers=hdr(admin),
        ).status_code
        == 409
    )

    # Update status to expired and query via status=all&q=
    updated = client.patch(
        f"/api/admin/threats/{host}",
        json={"status": "expired"},
        headers=hdr(admin),
    )
    assert updated.status_code == 200
    assert updated.json()["status"] == "expired"

    listed = client.get(
        f"/api/admin/threats?status=all&q={host}",
        headers=hdr(admin),
    )
    assert listed.status_code == 200
    assert any(item["host"] == host and item["status"] == "expired" for item in listed.json()["items"])


def test_admin_datasets_charts_and_register_model():
    user_token = new_user_token()
    admin = make_admin_token()

    assert client.get("/api/admin/datasets", headers=hdr(user_token)).status_code == 403
    ds = client.get("/api/admin/datasets", headers=hdr(admin))
    assert ds.status_code == 200
    body = ds.json()
    assert body["available"] is True
    assert body["feature_count"] == 26
    assert len(body["test_benchmarks"]) >= 1
    assert any(c["filename"] == "roc_curves.png" for c in body["charts"])

    chart = client.get("/api/admin/datasets/charts/model/roc_curves.png", headers=hdr(admin))
    assert chart.status_code == 200
    assert chart.headers["content-type"] == "image/png"
    assert client.get("/api/admin/datasets/charts/model/../../secret.png", headers=hdr(admin)).status_code == 404

    reg = client.post(
        "/api/admin/model-versions/register-current",
        json={"activate": True, "notes": "Phase 9 verification"},
        headers=hdr(admin),
    )
    assert reg.status_code == 201
    assert reg.json()["is_serving"] is True
    assert reg.json()["is_active"] is True


def test_history_and_audit_search():
    token = new_user_token()
    client.post("/api/detect", json={"url": "https://www.wikipedia.org"}, headers=hdr(token))
    client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(token))

    filtered = client.get("/api/history?q=wikipedia", headers=hdr(token))
    assert filtered.status_code == 200
    assert filtered.json()["total"] == 1
    assert filtered.json()["items"][0]["host"] == "wikipedia.org"

    admin = make_admin_token()
    client.get("/api/admin/users", headers=hdr(admin))
    logs = client.get("/api/admin/audit-logs?q=admin_list_users", headers=hdr(admin))
    assert logs.status_code == 200
    assert len(logs.json()["items"]) >= 1
    assert all(
        "admin_list_users" in (item["action"] + (item["detail"] or ""))
        for item in logs.json()["items"]
    )



