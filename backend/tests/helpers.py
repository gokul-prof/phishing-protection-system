import uuid

from fastapi.testclient import TestClient
from sqlalchemy import select

from app.core.database import SessionLocal
from app.main import app
from app.models.user import User

client = TestClient(app)
PASSWORD = "StrongPass123"
PHISHING_URL = "http://paypal-secure-login.verify-account-update.xyz/signin?id=88123"


def new_user_token() -> str:
    email = f"user_{uuid.uuid4().hex[:8]}@testuser.com"
    client.post(
        "/api/auth/register",
        json={"email": email, "full_name": "Test User", "password": PASSWORD},
    )
    r = client.post("/api/auth/login", data={"username": email, "password": PASSWORD})
    return r.json()["access_token"]


def make_admin_token() -> str:
    """Test user-a DB-la direct-aa admin aakkum (API-la admin aaga vazhi illa)."""
    email = f"admin_{uuid.uuid4().hex[:8]}@testuser.com"
    client.post(
        "/api/auth/register",
        json={"email": email, "full_name": "Test Admin", "password": PASSWORD},
    )
    with SessionLocal() as db:
        user = db.scalar(select(User).where(User.email == email))
        user.role = "admin"
        db.commit()
    r = client.post("/api/auth/login", data={"username": email, "password": PASSWORD})
    return r.json()["access_token"]


def hdr(token: str) -> dict:
    return {"Authorization": f"Bearer {token}"}
