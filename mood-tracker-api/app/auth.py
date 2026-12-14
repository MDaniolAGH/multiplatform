"""
Authentication and authorisation utilities.

This module provides:
    - Password hashing and verification with bcrypt.
    - JWT access & refresh token creation (PyJWT).
    - A FastAPI dependency (`get_current_user`) that extracts and
      validates the Bearer token from incoming requests.
"""

import uuid
from datetime import datetime, timedelta, timezone

import bcrypt
import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy.orm import Session

from app.config import (
    ACCESS_TOKEN_EXPIRE_MINUTES,
    ALGORITHM,
    REFRESH_TOKEN_EXPIRE_DAYS,
    SECRET_KEY,
)
from app.database import get_db
from app.models import User
from app.schemas import PASSWORD_MAX_BYTES, TokenData

# ---------------------------------------------------------------------------
# Password hashing
# ---------------------------------------------------------------------------

# bcrypt is slow on purpose, which makes brute-force attacks impractical.
# Each extra round doubles the work; 12 takes a fraction of a second.
BCRYPT_ROUNDS = 12


def hash_password(password: str) -> str:
    """
    Return the bcrypt hash of a plain-text password.

    The schema (`UserCreate`) has already checked that the password fits
    in bcrypt's 72-byte limit; bcrypt raises ValueError otherwise.
    """
    salt = bcrypt.gensalt(rounds=BCRYPT_ROUNDS)
    return bcrypt.hashpw(password.encode("utf-8"), salt).decode("ascii")


def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Check a plain-text password against its stored hash."""
    try:
        password_bytes = plain_password.encode("utf-8")
    except UnicodeEncodeError:
        return False
    if len(password_bytes) > PASSWORD_MAX_BYTES:
        # Registration never accepts such a password, so it cannot match.
        # (bcrypt itself would raise ValueError here.)
        return False
    return bcrypt.checkpw(password_bytes, hashed_password.encode("ascii"))


# ---------------------------------------------------------------------------
# JWT token helpers
# ---------------------------------------------------------------------------

def _create_token(user_id: int, token_type: str, lifetime: timedelta) -> str:
    """
    Create a signed JWT.

    The payload ("claims") contains:
        - sub  : the user ID (as a string, per JWT convention).
        - type : "access" or "refresh", so one cannot be used as the other.
        - iat  : issued-at time.
        - exp  : expiry time.
        - jti  : a unique token ID, so two tokens issued in the same
                 second still differ.

    The payload is signed, not encrypted: anyone holding the token can
    read it, but nobody without SECRET_KEY can change it.
    """
    now = datetime.now(timezone.utc)
    payload = {
        "sub": str(user_id),
        "type": token_type,
        "iat": now,
        "exp": now + lifetime,
        "jti": uuid.uuid4().hex,
    }
    return jwt.encode(payload, SECRET_KEY, algorithm=ALGORITHM)


def create_access_token(user_id: int) -> str:
    """Create a short-lived access token (ACCESS_TOKEN_EXPIRE_MINUTES)."""
    return _create_token(user_id, "access", timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES))


def create_refresh_token(user_id: int) -> str:
    """
    Create a long-lived refresh token (REFRESH_TOKEN_EXPIRE_DAYS).

    Refresh tokens let the client obtain a new access token without
    asking the user to log in again.
    """
    return _create_token(user_id, "refresh", timedelta(days=REFRESH_TOKEN_EXPIRE_DAYS))


def credentials_exception() -> HTTPException:
    """The 401 error for a missing user or an invalid, expired or wrong-type token."""
    return HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )


def decode_token(token: str, expected_type: str = "access") -> TokenData:
    """
    Decode and validate a JWT.

    Raises `HTTPException(401, "Could not validate credentials")` if the
    token is malformed, has a bad signature, has expired, or is of the
    wrong type (e.g. a refresh token used as an access token).
    """
    try:
        payload = jwt.decode(
            token,
            SECRET_KEY,
            algorithms=[ALGORITHM],  # never accept an algorithm we did not choose
            options={"require": ["exp", "sub"]},
        )
        if payload.get("type") != expected_type:
            raise credentials_exception()
        return TokenData(user_id=int(payload["sub"]))
    except (jwt.InvalidTokenError, ValueError):
        raise credentials_exception() from None


# ---------------------------------------------------------------------------
# FastAPI dependency -- extracts the current authenticated user
# ---------------------------------------------------------------------------

# `OAuth2PasswordBearer` tells FastAPI where to find the token.
# It also powers the "Authorize" button in the Swagger UI.
# A request without an `Authorization: Bearer ...` header is rejected
# by this dependency with 401 "Not authenticated".
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/login")


def get_current_user(
    token: str = Depends(oauth2_scheme),
    db: Session = Depends(get_db),
) -> User:
    """
    FastAPI dependency that returns the authenticated `User` object.

    Usage:
        @router.get("/protected")
        def protected_route(user: User = Depends(get_current_user)):
            ...
    """
    token_data = decode_token(token, expected_type="access")

    user = db.query(User).filter(User.id == token_data.user_id).first()
    if user is None:
        # The token is genuine but its account no longer exists.
        raise credentials_exception()
    return user
