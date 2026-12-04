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
