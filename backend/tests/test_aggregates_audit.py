import uuid
from datetime import datetime, timezone

from sqlalchemy import func, select

from app.core.database import SessionLocal
from app.models.audit_log import AuditLog
from app.models.scan_statistic import ScanStatistic
from app.models.threat_entry import ThreatEntry
from app.models.user import User
from tests.helpers import PASSWORD, PHISHING_URL, client, hdr, make_admin_token, new_user_token

PHISH_HOST = "paypal-secure-login.verify-account-update.xyz"


def stat_count(verdict: str) -> int:
    today = datetime.now(timezone.utc).date()
    with SessionLocal() as db:
        row = db.scalar(
            select(ScanStatistic).where(
                ScanStatistic.stat_date == today, ScanStatistic.verdict == verdict
            )
        )
        return row.count if row else 0


def threat_detections(host: str) -> int:
    with SessionLocal() as db:
        row = db.scalar(select(ThreatEntry).where(ThreatEntry.host == host))
        return row.detections if row else 0


def audit_count(action: str, user_id=None) -> int:
    with SessionLocal() as db:
        q = select(func.count()).select_from(AuditLog).where(AuditLog.action == action)
        if user_id is not None:
            q = q.where(AuditLog.user_id == user_id)
        return db.scalar(q)


def user_id_of(email: str) -> int:
    with SessionLocal() as db:
        return db.scalar(select(User.id).where(User.email == email))


def test_phishing_scan_updates_threat_and_statistics():
    token = new_user_token()
    before_threat = threat_detections(PHISH_HOST)
    before_stat = stat_count("phishing")

    r = client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(token))
    assert r.json()["verdict"] == "phishing"

    assert threat_detections(PHISH_HOST) == before_threat + 1
    assert stat_count("phishing") == before_stat + 1


def test_legitimate_scan_counts_but_creates_no_threat():
    token = new_user_token()
    before_stat = stat_count("legitimate")
    client.post("/api/detect", json={"url": "https://www.google.com"}, headers=hdr(token))
    assert stat_count("legitimate") == before_stat + 1
    assert threat_detections("google.com") == 0


def test_anonymous_scan_is_not_counted():
    before_legit = stat_count("legitimate")
    before_threat = threat_detections(PHISH_HOST)
    client.post("/api/detect", json={"url": "https://www.google.com"})
    client.post("/api/detect", json={"url": PHISHING_URL})
    assert stat_count("legitimate") == before_legit
    assert threat_detections(PHISH_HOST) == before_threat


def test_register_login_logout_are_audited():
    email = f"audit_{uuid.uuid4().hex[:8]}@testuser.com"
    client.post(
        "/api/auth/register",
        json={"email": email, "full_name": "Audit User", "password": PASSWORD},
    )
    uid = user_id_of(email)
    assert audit_count("register", uid) == 1

    token = client.post(
        "/api/auth/login", data={"username": email, "password": PASSWORD}
    ).json()["access_token"]
    assert audit_count("login_success", uid) == 1

    client.post("/api/auth/logout", headers=hdr(token))
    assert audit_count("logout", uid) == 1


def test_failed_login_audited_without_storing_unknown_email():
    unknown = f"nobody_{uuid.uuid4().hex[:8]}@testuser.com"
    before = audit_count("login_failed")
    r = client.post("/api/auth/login", data={"username": unknown, "password": "WrongPass999"})
    assert r.status_code == 401
    assert audit_count("login_failed") == before + 1

    with SessionLocal() as db:
        leaked = db.scalar(
            select(func.count())
            .select_from(AuditLog)
            .where((AuditLog.target == unknown) | (AuditLog.detail.contains(unknown)))
        )
    assert leaked == 0


def test_admin_audit_log_endpoint():
    admin = make_admin_token()
    normal = new_user_token()

    assert client.get("/api/admin/audit-logs").status_code == 401
    assert client.get("/api/admin/audit-logs", headers=hdr(normal)).status_code == 403

    client.get("/api/admin/users", headers=hdr(admin))
    r = client.get("/api/admin/audit-logs?action=admin_list_users", headers=hdr(admin))
    assert r.status_code == 200
    body = r.json()
    assert body["total"] >= 1
    assert all(item["action"] == "admin_list_users" for item in body["items"])
    assert "password" not in r.text


def test_admin_threats_come_from_threat_database():
    token = new_user_token()
    client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(token))
    admin = make_admin_token()
    r = client.get("/api/admin/threats?page_size=100", headers=hdr(admin))
    assert r.status_code == 200
    entry = next(t for t in r.json()["items"] if t["host"] == PHISH_HOST)
    assert entry["detections"] >= 1
    assert entry["source"] == "model_detection"
    assert entry["status"] == "active"
    assert "user_id" not in r.text and "email" not in r.text


def test_daily_statistics_endpoint():
    token = new_user_token()
    client.post("/api/detect", json={"url": PHISHING_URL}, headers=hdr(token))
    admin = make_admin_token()
    r = client.get("/api/admin/statistics/daily?days=7", headers=hdr(admin))
    assert r.status_code == 200
    days = r.json()
    assert len(days) >= 1
    assert set(days[-1]) == {"stat_date", "legitimate", "suspicious", "phishing"}
    assert days[-1]["phishing"] >= 1