import uuid

from sqlalchemy import select

from app.core.database import SessionLocal
from app.models.scan_history import ScanHistory
from app.models.threat_entry import ThreatEntry
from app.models.user import User
from tests.helpers import PASSWORD, client, hdr, make_admin_token, new_user_token


def make_user():
    email = f"fp_{uuid.uuid4().hex[:8]}@testuser.com"
    client.post(
        "/api/auth/register",
        json={"email": email, "full_name": "FP User", "password": PASSWORD},
    )
    token = client.post(
        "/api/auth/login", data={"username": email, "password": PASSWORD}
    ).json()["access_token"]
    return email, token


def add_scan(email, verdict="phishing", host=None):
    """Model-a nambaama, scan row-a direct-aa DB-la create pannum (test deterministic-aa irukka)."""
    host = host or f"fp-host-{uuid.uuid4().hex[:8]}.xyz"
    scan_id = uuid.uuid4().hex
    with SessionLocal() as db:
        uid = db.scalar(select(User.id).where(User.email == email))
        db.add(
            ScanHistory(
                scan_id=scan_id,
                user_id=uid,
                url=f"{host}/login",
                host=host,
                verdict=verdict,
                risk_score=0.9,
                reason="ML model",
                model_name="XGBoost",
            )
        )
        db.commit()
    return scan_id, host


def test_report_and_list_own_reports():
    email, token = make_user()
    scan_id, host = add_scan(email)
    r = client.post(
        "/api/false-positives",
        json={"scan_id": scan_id, "comment": "  This is my own shop website  "},
        headers=hdr(token),
    )
    assert r.status_code == 201
    body = r.json()
    assert body["status"] == "pending"
    assert body["host"] == host
    assert body["comment"] == "This is my own shop website"

    mine = client.get("/api/false-positives", headers=hdr(token)).json()
    assert mine["total"] == 1

    other = new_user_token()
    assert client.get("/api/false-positives", headers=hdr(other)).json()["total"] == 0


def test_report_validation_rules():
    email, token = make_user()
    legit_id, _ = add_scan(email, verdict="legitimate")
    phish_id, _ = add_scan(email)

    assert client.post("/api/false-positives", json={"scan_id": legit_id}, headers=hdr(token)).status_code == 400
    assert client.post("/api/false-positives", json={"scan_id": "not-a-valid-id"}, headers=hdr(token)).status_code == 422
    assert client.post("/api/false-positives", json={"scan_id": uuid.uuid4().hex}, headers=hdr(token)).status_code == 404

    assert client.post("/api/false-positives", json={"scan_id": phish_id}, headers=hdr(token)).status_code == 201
    assert client.post("/api/false-positives", json={"scan_id": phish_id}, headers=hdr(token)).status_code == 409

    # Vera user-oda scan-a report panna mudiyaadhu
    other = new_user_token()
    assert client.post("/api/false-positives", json={"scan_id": phish_id}, headers=hdr(other)).status_code == 404
    assert client.post("/api/false-positives", json={"scan_id": phish_id}).status_code == 401


def test_admin_false_positive_endpoints_need_admin():
    normal = new_user_token()
    assert client.get("/api/admin/false-positives").status_code == 401
    assert client.get("/api/admin/false-positives", headers=hdr(normal)).status_code == 403
    assert (
        client.patch(
            "/api/admin/false-positives/" + "a" * 32,
            json={"decision": "approved"},
            headers=hdr(normal),
        ).status_code
        == 403
    )


def test_admin_approve_marks_host_safe_and_detect_respects_it():
    tag = uuid.uuid4().hex[:8]
    host = f"secure-login-verify-account-update-{tag}.xyz"
    email, token = make_user()
    scan_id, _ = add_scan(email, host=host)
    report_id = client.post(
        "/api/false-positives", json={"scan_id": scan_id}, headers=hdr(token)
    ).json()["report_id"]

    admin = make_admin_token()
    pending = client.get("/api/admin/false-positives?status=pending&page_size=100", headers=hdr(admin)).json()
    assert report_id in [i["report_id"] for i in pending["items"]]

    # Approve aaguradhukku munnadhi threat row maaraadhu
    with SessionLocal() as db:
        row = db.scalar(select(ThreatEntry).where(ThreatEntry.host == host))
        assert row is None or row.status != "false_positive"

    r = client.patch(
        f"/api/admin/false-positives/{report_id}",
        json={"decision": "approved"},
        headers=hdr(admin),
    )
    assert r.status_code == 200
    assert r.json()["status"] == "approved"
    assert r.json()["reviewed_by"] is not None

    with SessionLocal() as db:
        row = db.scalar(select(ThreatEntry).where(ThreatEntry.host == host))
        assert row is not None and row.status == "false_positive"

    d = client.post("/api/detect", json={"url": f"http://{host}/signin"})
    assert d.status_code == 200
    assert d.json()["verdict"] == "legitimate"


def test_admin_reject_changes_nothing_and_double_review_conflicts():
    email, token = make_user()
    scan_id, host = add_scan(email)
    report_id = client.post(
        "/api/false-positives", json={"scan_id": scan_id}, headers=hdr(token)
    ).json()["report_id"]

    admin = make_admin_token()
    r = client.patch(
        f"/api/admin/false-positives/{report_id}", json={"decision": "rejected"}, headers=hdr(admin)
    )
    assert r.status_code == 200 and r.json()["status"] == "rejected"

    with SessionLocal() as db:
        row = db.scalar(select(ThreatEntry).where(ThreatEntry.host == host))
        assert row is None or row.status != "false_positive"

    again = client.patch(
        f"/api/admin/false-positives/{report_id}", json={"decision": "approved"}, headers=hdr(admin)
    )
    assert again.status_code == 409

    missing = client.patch(
        "/api/admin/false-positives/" + "b" * 32, json={"decision": "approved"}, headers=hdr(admin)
    )
    assert missing.status_code == 404