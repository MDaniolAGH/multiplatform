"""
Pydantic schemas (data-transfer objects).

These schemas separate the *API contract* from the *database models*.
FastAPI uses them for:
    1. Request body validation and parsing.
    2. Response serialisation (what the client sees).
    3. Automatic OpenAPI / Swagger documentation.

Invalid input is rejected here, before any route code runs, with
FastAPI's standard 422 response.
"""

from datetime import datetime, timezone
from typing import Annotated

from pydantic import AfterValidator, BaseModel, EmailStr, Field, field_validator
from pydantic_core import PydanticCustomError

# bcrypt only looks at the first 72 bytes of a password. Longer
# passwords are rejected rather than silently truncated.
PASSWORD_MIN_LENGTH = 6
PASSWORD_MAX_BYTES = 72


# ---------------------------------------------------------------------------
# Reusable checks and types
# ---------------------------------------------------------------------------

def _password_fits_bcrypt(value: str) -> str:
    """Reject passwords longer than bcrypt's 72-byte limit."""
    if len(value.encode("utf-8")) > PASSWORD_MAX_BYTES:
        # A custom error type gives a clear `msg` and a stable `type` in the 422 body.
        raise PydanticCustomError(
            "password_too_long",
            "Password must be at most {max_bytes} bytes in UTF-8 "
            "(a letter such as 'a' takes 1 byte, 'ą' takes 2, an emoji takes 4)",
            {"max_bytes": PASSWORD_MAX_BYTES},
        )
    return value


def _as_utc(value: datetime) -> datetime:
    """Express a datetime in UTC, so that it is serialised with a 'Z'."""
    if value.tzinfo is None:
        # Values from the database are already UTC (see models.UTCDateTime).
        return value.replace(tzinfo=timezone.utc)
    return value.astimezone(timezone.utc)


# A datetime that always appears in JSON as UTC, e.g. "2026-12-07T23:29:24.415503Z".
UtcDatetime = Annotated[datetime, AfterValidator(_as_utc)]


# ---------------------------------------------------------------------------
# Auth / User schemas
# ---------------------------------------------------------------------------

class UserCreate(BaseModel):
    """Schema for the registration request body."""
    email: EmailStr
    username: str = Field(..., min_length=3, max_length=100)
    password: str = Field(
        ...,
        min_length=PASSWORD_MIN_LENGTH,
        description=(
            f"At least {PASSWORD_MIN_LENGTH} characters and at most "
            f"{PASSWORD_MAX_BYTES} bytes in UTF-8 (the bcrypt limit)."
        ),
    )

    # Runs after the length check above. Strings with a length limit also
    # reject text that is not valid Unicode (e.g. an unpaired surrogate
    # "\ud800" in the JSON) with the error type "string_unicode".
    @field_validator("password")
    @classmethod
    def password_must_fit_bcrypt(cls, value: str) -> str:
        return _password_fits_bcrypt(value)


class UserResponse(BaseModel):
    """Schema returned whenever user data is sent to the client."""
    id: int
    email: EmailStr
    username: str
    created_at: UtcDatetime

    model_config = {"from_attributes": True}


class Token(BaseModel):
    """Schema returned after a successful login or token refresh."""
    access_token: str
    refresh_token: str
    token_type: str = "bearer"


class RefreshRequest(BaseModel):
    """Schema for the POST /auth/refresh request body."""
    refresh_token: str = Field(..., description="The refresh token from login or the last refresh.")


class TokenData(BaseModel):
    """
    Internal schema extracted from a decoded JWT.
    Not returned to the client directly.
    """
    user_id: int | None = None


# ---------------------------------------------------------------------------
# Mood schemas
# ---------------------------------------------------------------------------

class MoodCreate(BaseModel):
    """Schema for creating (POST) or replacing (PUT) a mood entry."""
    score: int = Field(..., ge=1, le=10, description="Mood score from 1 (worst) to 10 (best)")
    note: str | None = Field(None, max_length=2000, description="Optional journal note")

class MoodResponse(BaseModel):
    """Schema returned for a single mood entry."""
    id: int
    score: int
    note: str | None
    created_at: UtcDatetime

    model_config = {"from_attributes": True}


class MoodList(BaseModel):
    """Paginated list wrapper for mood entries."""
    entries: list[MoodResponse]
    total: int


class MoodStats(BaseModel):
    """Summary statistics for a user's mood entries."""
    total_entries: int
    average_score: float | None
    min_score: int | None
    max_score: int | None
    date_from: UtcDatetime | None
    date_to: UtcDatetime | None
