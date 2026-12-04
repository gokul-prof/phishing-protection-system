import uuid

from sqlalchemy import select

from app.core.database import SessionLocal
from app.models.model_version import ModelVersion
from app.services.model_registry_service import current_model_sha256, register_current_model
from tests.helpers import client, hdr, make_admin_token, new_user_token


def test_register_current_model_is_idempotent():
    with SessionLocal() as db:
        row1, _ = register_current_model(db)
        row2, created2 = register_current_model(db)
        assert created2 is False
        assert row1.id == row2.id
        assert row1.artifact_sha256 == current_model_sha256()
        assert len(row1.artifact_sha256) == 64


def test_activate_leaves_exactly_one_active():
    tag = uuid.uuid4().hex[:8]
    with SessionLocal() as db:
        db.add(
            ModelVersion(
                version=f"fake-{tag}", model_name="X", threshold=0.5,
                artifact_sha256="f" * 64, is_active=True,
            )
        )
        db.commit()
        row, _ = register_current_model(db, activate=True)
        actives = db.scalars(select(ModelVersion).where(ModelVersion.is_active.is_(True))).all()
        assert [a.id for a in actives] == [row.id]


def test_admin_model_versions_endpoint():
    with SessionLocal() as db:
        row, _ = register_current_model(db)
        sha = row.artifact_sha256

    assert client.get("/api/admin/model-versions").status_code == 401
    assert client.get("/api/admin/model-versions", headers=hdr(new_user_token())).status_code == 403

    admin = make_admin_token()
    r = client.get("/api/admin/model-versions", headers=hdr(admin))
    assert r.status_code == 200
    match = [v for v in r.json() if v["artifact_sha256"] == sha]
    assert len(match) == 1
    assert match[0]["is_serving"] is True
    assert match[0]["model_name"]
