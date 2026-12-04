import uuid
from datetime import date

from sqlalchemy import select

from app.core.database import SessionLocal
from app.models import (
    AuditLog,
    FalsePositiveReport,
    ModelVersion,
    ScanStatistic,
    ThreatEntry,
    User,
)


def test_new_tables_insert_and_read():
    tag = uuid.uuid4().hex[:8]
    with SessionLocal() as db:
        user = User(email=f"m_{tag}@testuser.com", full_name="Model Test", password_hash="x")
        db.add(user)
        db.commit()
        db.refresh(user)

        db.add_all(
            [
                ThreatEntry(host=f"bad-{tag}.xyz", source="model_detection", confidence=0.9),
                ScanStatistic(stat_date=date(2000, 1, 1), verdict="phishing", count=3),
                ModelVersion(version=f"test-{tag}", model_name="XGBoost", threshold=0.78),
                FalsePositiveReport(user_id=user.id, scan_id="a" * 32, host="good-site.com"),
                AuditLog(user_id=user.id, action="login", ip_address="127.0.0.1"),
            ]
        )
        db.commit()

        threat = db.scalar(select(ThreatEntry).where(ThreatEntry.host == f"bad-{tag}.xyz"))
        assert threat.status == "active" and threat.detections == 1

        report = db.scalar(select(FalsePositiveReport).where(FalsePositiveReport.user_id == user.id))
        assert report.status == "pending" and len(report.report_id) == 32

        version = db.scalar(select(ModelVersion).where(ModelVersion.version == f"test-{tag}"))
        assert version.is_active is False

        log = db.scalar(select(AuditLog).where(AuditLog.user_id == user.id))
        assert log.action == "login"

        stat = db.scalar(
            select(ScanStatistic).where(
                ScanStatistic.stat_date == date(2000, 1, 1), ScanStatistic.verdict == "phishing"
            )
        )
        assert stat.count == 3