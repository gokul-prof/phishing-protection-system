import sys
from pathlib import Path

# backend folder-a import path-la serkkum
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from sqlalchemy import select  # noqa: E402

from app import models  # noqa: E402,F401
from app.core.database import SessionLocal  # noqa: E402
from app.models.user import User  # noqa: E402
from app.services.audit_service import audit  # noqa: E402


def main():
    if len(sys.argv) != 2:
        print("Usage: python scripts\\make_admin.py user@example.com")
        sys.exit(1)

    email = sys.argv[1].strip().lower()
    with SessionLocal() as db:
        user = db.scalar(select(User).where(User.email == email))
        if user is None:
            print("User kidaikkala. Mudhalil /api/auth/register-la register pannunga.")
            sys.exit(1)
        user.role = "admin"
        db.commit()
        audit(db, "make_admin", user_id=user.id, detail="role set to admin by local script")
        print(f"{email} ippo admin.")


if __name__ == "__main__":
    main()