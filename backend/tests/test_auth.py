import uuid

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)
PASSWORD = "StrongPass123"


def new_email():
    return f"user_{uuid.uuid4().hex[:8]}@testuser.com"


def register(email=None, password=PASSWORD):
    email = email or new_email()
    r = client.post(
        "/api/auth/register",
        json={"email": email, "full_name": "Test User", "password": password},
    )
    return email, r


def login(email, password=PASSWORD):
    return client.post("/api/auth/login", data={"username": email, "password": password})


def auth_header(token):
    return {"Authorization": f"Bearer {token}"}


def test_register_success_and_no_password_in_response():
    email, r = register()
    assert r.status_code == 201
    body = r.json()
    assert body["email"] == email
    assert "password" not in body and "password_hash" not in body


def test_register_duplicate_email():
    email, _ = register()
    _, r = register(email)
    assert r.status_code == 409


def test_register_weak_passwords_rejected():
    _, r1 = register(password="short1")
    _, r2 = register(password="onlylettersnodigits")
    assert r1.status_code == 422
    assert r2.status_code == 422


def test_login_success_and_profile():
    email, _ = register()
    r = login(email)
    assert r.status_code == 200
    token = r.json()["access_token"]
    p = client.get("/api/auth/profile", headers=auth_header(token))
    assert p.status_code == 200
    assert p.json()["email"] == email


def test_login_wrong_password_and_unknown_email_same_error():
    email, _ = register()
    r1 = login(email, "WrongPass999")
    r2 = login(new_email())
    assert r1.status_code == 401 and r2.status_code == 401
    assert r1.json() == r2.json()


def test_profile_without_token_is_401():
    assert client.get("/api/auth/profile").status_code == 401


def test_profile_with_garbage_token_is_401():
    r = client.get("/api/auth/profile", headers=auth_header("not.a.token"))
    assert r.status_code == 401


def test_logout_revokes_token():
    email, _ = register()
    token = login(email).json()["access_token"]
    assert client.post("/api/auth/logout", headers=auth_header(token)).status_code == 200
    r = client.get("/api/auth/profile", headers=auth_header(token))
    assert r.status_code == 401