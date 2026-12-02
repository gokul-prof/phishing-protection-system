import uuid
from datetime import datetime, timedelta, timezone

import bcrypt
import jwt

from app.core.config import settings


def hash_password(password: str) -> str:
    return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt()).decode("utf-8")


def verify_password(password: str, password_hash: str) -> bool:
    try:
        return bcrypt.checkpw(password.encode("utf-8"), password_hash.encode("utf-8"))
    except ValueError:
        return False


# User illaadha email-ku login try pannina kooda same neram edukka (timing attack thavirkka)
DUMMY_HASH = hash_password("dummy-password-for-timing")


def create_access_token(user_id: int) -> tuple[str, int]:
    """(token, expires_in_seconds) tharum."""
    now = datetime.now(timezone.utc)
    expires = timedelta(minutes=settings.access_token_expire_minutes)
    payload = {
        "sub": str(user_id),
        "jti": uuid.uuid4().hex,
        "iat": now,
        "exp": now + expires,
    }
    token = jwt.encode(payload, settings.secret_key, algorithm=settings.jwt_algorithm)
    return token, int(expires.total_seconds())


def decode_token(token: str) -> dict:
    """Invalid / expired na jwt.PyJWTError raise aagum."""
    return jwt.decode(token, settings.secret_key, algorithms=[settings.jwt_algorithm])