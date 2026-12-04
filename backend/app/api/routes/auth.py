from datetime import datetime, timezone

import jwt
from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.security import OAuth2PasswordRequestForm
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.api.deps import get_current_user, oauth2_scheme
from app.core.database import get_db
from app.core.rate_limit import rate_limit
from app.core.security import (
    DUMMY_HASH,
    create_access_token,
    decode_token,
    hash_password,
    verify_password,
)
from app.models.revoked_token import RevokedToken
from app.models.user import User
from app.schemas.auth import RegisterRequest, TokenResponse, UserOut
from app.services.audit_service import audit

router = APIRouter(prefix="/auth", tags=["Authentication"])


@router.post(
    "/register",
    response_model=UserOut,
    status_code=201,
    dependencies=[Depends(rate_limit("register", 5))],
)
def register(request: Request, payload: RegisterRequest, db: Session = Depends(get_db)):
    email = payload.email.lower()
    if db.scalar(select(User).where(User.email == email)):
        raise HTTPException(status_code=409, detail="Email already registered")

    user = User(
        email=email,
        full_name=payload.full_name,
        password_hash=hash_password(payload.password),
    )
    db.add(user)
    try:
        db.commit()
    except IntegrityError:  # rendu request ore neram vandha
        db.rollback()
        raise HTTPException(status_code=409, detail="Email already registered")
    db.refresh(user)
    audit(db, "register", request, user_id=user.id)
    return user


@router.post(
    "/login",
    response_model=TokenResponse,
    dependencies=[Depends(rate_limit("login", 10))],
)
def login(
    request: Request,
    form: OAuth2PasswordRequestForm = Depends(),
    db: Session = Depends(get_db),
):
    """Form field 'username' = email."""
    user = db.scalar(select(User).where(User.email == form.username.strip().lower()))
    if user is None:
        verify_password(form.password, DUMMY_HASH)  # timing same-aa irukka
        ok = False
    else:
        ok = verify_password(form.password, user.password_hash) and user.is_active

    if not ok:
        # Theriyaadha account-ku email store pannaadhu (password type pannirukkalaam)
        audit(
            db,
            "login_failed",
            request,
            user_id=user.id if user else None,
            detail="wrong password or inactive account" if user else "unknown account",
        )
        raise HTTPException(
            status_code=401,
            detail="Incorrect email or password",
            headers={"WWW-Authenticate": "Bearer"},
        )

    token, expires_in = create_access_token(user.id)
    audit(db, "login_success", request, user_id=user.id)
    return TokenResponse(access_token=token, expires_in=expires_in)


@router.post("/logout")
def logout(
    request: Request,
    token: str = Depends(oauth2_scheme),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    try:
        payload = decode_token(token)
    except jwt.PyJWTError:
        raise HTTPException(status_code=401, detail="Invalid or expired token")

    db.add(
        RevokedToken(
            jti=payload["jti"],
            expires_at=datetime.fromtimestamp(payload["exp"], tz=timezone.utc),
        )
    )
    db.commit()
    audit(db, "logout", request, user_id=user.id)
    return {"status": "success", "message": "Logged out"}


@router.get("/profile", response_model=UserOut)
def profile(user: User = Depends(get_current_user)):
    return user