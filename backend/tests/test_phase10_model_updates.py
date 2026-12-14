import shutil
from pathlib import Path

from app.services import (
    model_registry_service,
    model_update_service,
    prediction_service,
)
from tests.helpers import client, hdr, make_admin_token


def test_controlled_model_update_evaluate_promote_and_rollback(tmp_path: Path, monkeypatch):
    admin = make_admin_token()
    orig_art = Path(prediction_service.ARTIFACT_DIR)
    temp_art = tmp_path / "ml_artifacts"
    shutil.copytree(orig_art, temp_art)

    monkeypatch.setattr(prediction_service, "ARTIFACT_DIR", temp_art)
    monkeypatch.setattr(model_registry_service, "ARTIFACT_DIR", temp_art)
    monkeypatch.setattr(model_registry_service, "MODEL_FILE", temp_art / "best_model.joblib")
    monkeypatch.setattr(model_registry_service, "INFO_FILE", temp_art / "model_info.json")
    monkeypatch.setattr(model_update_service, "ARTIFACT_DIR", temp_art)
    monkeypatch.setattr(model_update_service, "CANDIDATES_ROOT", (temp_art / "candidates").resolve())
    monkeypatch.setattr(model_update_service, "BACKUPS_ROOT", (temp_art / "backups").resolve())
    prediction_service.reload_prediction_service()

    # Path traversal dataset rejected
    bad_path = client.post(
        "/api/admin/model-updates/evaluate",
        json={"dataset_relative_path": "../../backend/.env"},
        headers=hdr(admin),
    )
    assert bad_path.status_code == 400

    # Domain-diverse inline dataset (safe vs phishing hosts)
    rows = []
    for i in range(15):
        rows.append({"url": f"https://company-{i}.com/about", "label": 0})
        rows.append(
            {
                "url": f"http://paypal-login-verify-{i}.account-update-now-{i}.xyz/signin?token={i}999",
                "label": 1,
            }
        )

    ev = client.post(
        "/api/admin/model-updates/evaluate",
        json={"inline_rows": rows},
        headers=hdr(admin),
    )
    assert ev.status_code == 201
    cand = ev.json()
    assert cand["candidate_id"].startswith("cand-")
    assert cand["train_rows"] > 0 and cand["test_rows"] > 0

    listed = client.get("/api/admin/model-updates/candidates", headers=hdr(admin))
    assert listed.status_code == 200
    assert any(c["candidate_id"] == cand["candidate_id"] for c in listed.json()["items"])

    # If candidate didn't pass gate on tiny synthetic batch, non-forced promote must fail cleanly
    if not cand["passed_gate"]:
        blocked = client.post(
            f"/api/admin/model-updates/{cand['candidate_id']}/promote",
            json={"force": False},
            headers=hdr(admin),
        )
        assert blocked.status_code == 400

    promo = client.post(
        f"/api/admin/model-updates/{cand['candidate_id']}/promote",
        json={"force": not cand["passed_gate"], "notes": "Step 10E promotion check"},
        headers=hdr(admin),
    )
    assert promo.status_code == 200
    p_body = promo.json()
    backup_version = p_body["backup_version"]
    assert p_body["promoted_version"]["is_active"] is True
    assert p_body["promoted_version"]["is_serving"] is True

    # Rollback to backup restores previous model version cleanly
    rb = client.post(
        f"/api/admin/model-versions/{backup_version}/rollback",
        headers=hdr(admin),
    )
    assert rb.status_code == 200
    assert rb.json()["version"] == backup_version
    assert rb.json()["is_active"] is True
    assert rb.json()["is_serving"] is True
    prediction_service.reload_prediction_service()
