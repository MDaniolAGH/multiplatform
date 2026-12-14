"""Registration, login, /auth/me and token refresh."""

from datetime import datetime, timedelta, timezone

import jwt
import pytest

import app.auth
from app.auth import hash_password, verify_password
from app.config import ALGORITHM, SECRET_KEY
from app.models import User

from conftest import PASSWORD

TOKEN_KEYS = {"access_token", "refresh_token", "token_type"}


def _make_token(sub="1", token_type="access", exp_delta=timedelta(minutes=5), key=SECRET_KEY):
    payload = {"sub": sub, "type": token_type, "exp": datetime.now(timezone.utc) + exp_delta}
    return jwt.encode(payload, key, algorithm=ALGORITHM)


def _bearer(token):
    return {"Authorization": f"Bearer {token}"}


# ---------------------------------------------------------------------------
# Password hashing (F06)
# ---------------------------------------------------------------------------

def test_hash_and_verify_with_default_cost(monkeypatch):
    monkeypatch.setattr(app.auth, "BCRYPT_ROUNDS", 12)
    hashed = hash_password("secret123")
    assert hashed.startswith("$2b$12$")
    assert verify_password("secret123", hashed)
    assert not verify_password("secret124", hashed)


def test_verify_rejects_overlong_and_unencodable_passwords_without_raising():
    hashed = hash_password("a" * 72)
    assert verify_password("a" * 72, hashed)
    assert not verify_password("a" * 73, hashed)  # bcrypt itself would raise
    assert not verify_password("ab\ud800cd", hashed)


# ---------------------------------------------------------------------------
# POST /auth/register
# ---------------------------------------------------------------------------

def test_register_ok(register):
    response = register()
    assert response.status_code == 201
    body = response.json()
    assert set(body) == {"id", "email", "username", "created_at"}
    assert body["email"] == "ala@example.com"
    assert body["username"] == "ala"
    assert isinstance(body["id"], int)
    assert body["created_at"].endswith("Z")


def test_register_duplicate_email(register):
    assert register().status_code == 201
    response = register(username="someone-else")
    assert response.status_code == 400
    assert response.json() == {"detail": "Email already registered"}


def test_register_duplicate_username(register):
    assert register().status_code == 201
    response = register(email="other@example.com")
    assert response.status_code == 400
    assert response.json() == {"detail": "Username already taken"}


def test_register_short_password(register):
    response = register(password="12345")
    assert response.status_code == 422
    (error,) = response.json()["detail"]
    assert error["loc"] == ["body", "password"]
    assert error["type"] == "string_too_short"


@pytest.mark.parametrize(
    "password",
    [
        "a" * 73,    # 73 bytes
        "a" * 128,   # the old max_length, still far over the limit
        "ą" * 37,    # only 37 characters, but 74 bytes
        "😀" * 19,   # 19 characters, 76 bytes
    ],
    ids=["73-ascii", "128-ascii", "37-polish", "19-emoji"],
)
def test_register_password_over_72_bytes_is_422(register, password):
    response = register(password=password)
    assert response.status_code == 422
    (error,) = response.json()["detail"]
    assert error["loc"] == ["body", "password"]
    assert error["type"] == "password_too_long"
    assert "72 bytes" in error["msg"]


@pytest.mark.parametrize("password", ["a" * 72, "ą" * 36, "😀" * 18], ids=["72-ascii", "36-polish", "18-emoji"])
def test_register_password_of_exactly_72_bytes_works(register, login, password):
    assert register(password=password).status_code == 201
    assert login(password=password).status_code == 200


def test_register_unpaired_surrogate_is_422_not_500(client):
    body = b'{"email": "ala@example.com", "username": "ala", "password": "abc\\ud800def"}'
    response = client.post("/auth/register", content=body, headers={"Content-Type": "application/json"})
    assert response.status_code == 422
    (error,) = response.json()["detail"]
    assert error["loc"] == ["body", "password"]
    assert error["type"] == "string_unicode"


def test_register_unpaired_surrogate_in_email_is_422(client):
    body = b'{"email": "a\\ud800@example.com", "username": "ala", "password": "secret123"}'
    response = client.post("/auth/register", content=body, headers={"Content-Type": "application/json"})
    assert response.status_code == 422
    assert response.json()["detail"][0]["loc"] == ["body", "email"]


@pytest.mark.parametrize(
    "field, value",
    [("email", "not-an-email"), ("username", "ab"), ("username", "x" * 101)],
)
def test_register_invalid_fields(client, field, value):
    body = {"email": "ala@example.com", "username": "ala", "password": PASSWORD, field: value}
    response = client.post("/auth/register", json=body)
    assert response.status_code == 422
    assert response.json()["detail"][0]["loc"] == ["body", field]


def test_register_stores_a_hash_not_the_password(register, db):
    register()
    user = db.query(User).one()
    assert user.hashed_password != PASSWORD
    assert user.hashed_password.startswith("$2b$")


# ---------------------------------------------------------------------------
# POST /auth/login (OAuth2 password form)
# ---------------------------------------------------------------------------

def test_login_ok(register, login):
    register()
    response = login()
    assert response.status_code == 200
    body = response.json()
    assert set(body) == TOKEN_KEYS
    assert body["token_type"] == "bearer"


@pytest.mark.parametrize(
    "email, password",
    [
        ("ala@example.com", "wrong-password"),
        ("nobody@example.com", PASSWORD),
        ("ala@example.com", "a" * 100),  # longer than bcrypt allows: still 401, not 500
    ],
    ids=["wrong-password", "unknown-email", "overlong-password"],
)
def test_login_failure_is_401(register, login, email, password):
    register()
    response = login(email=email, password=password)
    assert response.status_code == 401
    assert response.json() == {"detail": "Incorrect email or password"}
    assert response.headers["www-authenticate"] == "Bearer"


def test_login_with_json_body_is_422(client, register):
    register()
    response = client.post("/auth/login", json={"username": "ala@example.com", "password": PASSWORD})
    assert response.status_code == 422


# ---------------------------------------------------------------------------
# GET /auth/me
# ---------------------------------------------------------------------------

def test_me_with_token(client, auth_headers):
    response = client.get("/auth/me", headers=auth_headers)
    assert response.status_code == 200
    body = response.json()
    assert body["email"] == "ala@example.com"
    assert body["created_at"].endswith("Z")


def test_me_without_token_is_not_authenticated(client):
    response = client.get("/auth/me")
    assert response.status_code == 401
    assert response.json() == {"detail": "Not authenticated"}
    assert response.headers["www-authenticate"] == "Bearer"


def test_me_with_garbage_token(client):
    response = client.get("/auth/me", headers=_bearer("not-a-jwt"))
    assert response.status_code == 401
    assert response.json() == {"detail": "Could not validate credentials"}
    assert response.headers["www-authenticate"] == "Bearer"


def test_me_with_refresh_token_is_rejected(client, tokens):
    response = client.get("/auth/me", headers=_bearer(tokens["refresh_token"]))
    assert response.status_code == 401
    assert response.json() == {"detail": "Could not validate credentials"}


def test_me_with_expired_token(client, tokens, db):
    user_id = str(db.query(User).one().id)
    expired = _make_token(sub=user_id, exp_delta=timedelta(seconds=-1))
    response = client.get("/auth/me", headers=_bearer(expired))
    assert response.status_code == 401
    assert response.json() == {"detail": "Could not validate credentials"}


def test_me_with_token_signed_by_another_key(client, tokens, db):
    user_id = str(db.query(User).one().id)
    forged = _make_token(sub=user_id, key="another-key-that-is-at-least-32-bytes-long")
    assert client.get("/auth/me", headers=_bearer(forged)).status_code == 401


def test_me_with_unsigned_token(client, tokens, db):
    user_id = str(db.query(User).one().id)
    unsigned = jwt.encode({"sub": user_id, "type": "access"}, None, algorithm="none")
    assert client.get("/auth/me", headers=_bearer(unsigned)).status_code == 401


def test_me_after_user_deleted(client, auth_headers, db):
    db.query(User).delete()
    db.commit()
    response = client.get("/auth/me", headers=auth_headers)
    assert response.status_code == 401
    assert response.json() == {"detail": "Could not validate credentials"}


# ---------------------------------------------------------------------------
# POST /auth/refresh (F07): JSON body only
# ---------------------------------------------------------------------------

def test_refresh_with_json_body(client, tokens):
    response = client.post("/auth/refresh", json={"refresh_token": tokens["refresh_token"]})
    assert response.status_code == 200
    body = response.json()
    assert set(body) == TOKEN_KEYS
    assert body["token_type"] == "bearer"
    assert body["access_token"] != tokens["access_token"]
    assert body["refresh_token"] != tokens["refresh_token"]

    # The new access token works, and the new refresh token can be used again.
    assert client.get("/auth/me", headers=_bearer(body["access_token"])).status_code == 200
    again = client.post("/auth/refresh", json={"refresh_token": body["refresh_token"]})
    assert again.status_code == 200


def test_refresh_with_access_token_is_401(client, tokens):
    response = client.post("/auth/refresh", json={"refresh_token": tokens["access_token"]})
    assert response.status_code == 401
    assert response.json() == {"detail": "Could not validate credentials"}


@pytest.mark.parametrize(
    "body",
    [b'{"refresh_token": "garbage"}', b'{"refresh_token": ""}', b'{"refresh_token": "bad\\ud800"}'],
    ids=["garbage", "empty", "surrogate"],
)
def test_refresh_with_invalid_token_is_401(client, body):
    response = client.post("/auth/refresh", content=body, headers={"Content-Type": "application/json"})
    assert response.status_code == 401
    assert response.json() == {"detail": "Could not validate credentials"}


def test_refresh_with_expired_token_is_401(client, tokens, db):
    user_id = str(db.query(User).one().id)
    expired = _make_token(sub=user_id, token_type="refresh", exp_delta=timedelta(seconds=-1))
    response = client.post("/auth/refresh", json={"refresh_token": expired})
    assert response.status_code == 401


def test_refresh_after_user_deleted_is_401(client, tokens, db):
    db.query(User).delete()
    db.commit()
    response = client.post("/auth/refresh", json={"refresh_token": tokens["refresh_token"]})
    assert response.status_code == 401
    assert response.json() == {"detail": "Could not validate credentials"}


def test_refresh_without_body_is_422(client):
    response = client.post("/auth/refresh")
    assert response.status_code == 422
    assert response.json()["detail"][0]["loc"] == ["body"]


def test_refresh_without_field_is_422(client):
    response = client.post("/auth/refresh", json={})
    assert response.status_code == 422
    assert response.json()["detail"][0]["loc"] == ["body", "refresh_token"]


def test_refresh_as_query_parameter_is_no_longer_accepted(client, tokens):
    response = client.post("/auth/refresh", params={"refresh_token": tokens["refresh_token"]})
    assert response.status_code == 422
