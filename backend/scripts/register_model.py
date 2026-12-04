import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app import models  # noqa: E402,F401
from app.core.database import SessionLocal  # noqa: E402
from app.services.audit_service import audit  # noqa: E402
from app.services.model_registry_service import register_current_model  # noqa: E402


def main():
    p = argparse.ArgumentParser(description="Serve aagura model-a model_versions-la record pannum")
    p.add_argument("--version", help="Version label (default: auto, e.g. v1-ab12cd34)")
    p.add_argument("--activate", action="store_true", help="Idha 'active' version-aa record pannum")
    p.add_argument("--notes", help="Short note (max 255 chars)")
    args = p.parse_args()

    with SessionLocal() as db:
        try:
            row, created = register_current_model(
                db, version=args.version, activate=args.activate, notes=args.notes
            )
        except ValueError as e:
            print("Error:", e)
            sys.exit(1)

        # Session open-aa irukkumbodhe values-a eduthukkanum (audit commit pannina apram row expire aagum)
        summary = {
            "version": row.version,
            "model_name": row.model_name,
            "threshold": row.threshold,
            "sha256": row.artifact_sha256,
            "is_active": row.is_active,
        }
        audit(db, "register_model", target=summary["version"], detail=f"sha256={summary['sha256'][:12]}")

    print(("Registered" if created else "Already registered") + f": {summary['version']}")
    print(f"  model     : {summary['model_name']}, threshold {summary['threshold']}")
    print(f"  sha256    : {summary['sha256']}")
    print(f"  is_active : {summary['is_active']}")


if __name__ == "__main__":
    main()