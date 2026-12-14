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

import uuid
from datetime import datetime, timezone
from typing import Annotated, Literal

from pydantic import (
    AfterValidator,
    BaseModel,
    BeforeValidator,
    EmailStr,
    Field,
    ValidationInfo,
    field_validator,
)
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


def _datetime_with_offset(value: object) -> object:
    """
    Accept only an ISO 8601 date-time WITH an offset, converted to UTC.

    A date-time without an offset is refused, because the server cannot
    know which time zone the client meant (Dart's toIso8601String() on a
    local DateTime gives one). Numbers (Unix timestamps) are refused too:
    the contract is an ISO 8601 string.
    """
    if value is None:
        return None
    moment = value if isinstance(value, datetime) else None
    if isinstance(value, str):
        try:
            moment = datetime.fromisoformat(value)
        except ValueError:
            moment = None
    if moment is None or moment.tzinfo is None:
        raise PydanticCustomError(
            "datetime_without_offset",
            "Use an ISO 8601 date-time with an offset, e.g. 2026-12-07T10:00:00Z "
            "or 2026-12-07T11:00:00+01:00 (in Dart: dateTime.toUtc().toIso8601String())",
        )
    return moment.astimezone(timezone.utc)


# An incoming date-time: must carry an offset; stored and compared in UTC.
DatetimeWithOffset = Annotated[datetime, BeforeValidator(_datetime_with_offset)]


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
    """
    Schema returned for a single mood entry.

    `client_id` and `revision` were added for offline sync (Lecture 7);
    a client that does not know them can ignore them.
    """
    id: int
    client_id: str = Field(..., description="UUID of the entry, unique per user")
    revision: int = Field(..., description="1 when created, +1 on every change")
    score: int
    note: str | None
    created_at: UtcDatetime

    model_config = {"from_attributes": True}


# ---------------------------------------------------------------------------
# Offline sync: PUT /moods/by-client-id/{client_id}
# ---------------------------------------------------------------------------

class MoodUpsert(BaseModel):
    """
    One sync operation: create or update the entry with this client_id.

    `base_revision` is null for a create; for an update it is the revision
    this device last had acknowledged for the entry.
    """
    operation_id: uuid.UUID = Field(
        ..., description="New UUID for every new operation; the same UUID when resending it"
    )
    base_revision: int | None = Field(
        ..., ge=1, description="null to create; otherwise the last acknowledged revision"
    )
    score: int = Field(..., ge=1, le=10, description="Mood score from 1 (worst) to 10 (best)")
    note: str | None = Field(None, max_length=2000, description="Optional journal note")
    created_at: DatetimeWithOffset | None = Field(
        None,
        validate_default=True,  # so that the check below also runs when it is missing
        description="When the user recorded the entry; required to create, ignored on updates",
    )

    # Runs after base_revision has been validated (fields validate in order).
    @field_validator("created_at")
    @classmethod
    def created_at_required_to_create(cls, value: datetime | None, info: ValidationInfo):
        creating = "base_revision" in info.data and info.data["base_revision"] is None
        if creating and value is None:
            raise PydanticCustomError(
                "missing", "Field required when base_revision is null (a create)"
            )
        return value


class MoodSyncResponse(BaseModel):
    """
    The acknowledgement of an applied operation (201 created, 200 updated).

    `operation_id` is the operation that produced this revision. Inside a
    409 conflict (`server_entry`) it is null if that revision came from
    POST /moods, PUT /moods/{id} or the seed script.
    """
    id: int
    client_id: str
    revision: int
    operation_id: str | None
    score: int
    note: str | None
    created_at: UtcDatetime


class RevisionConflictDetail(BaseModel):
    code: Literal["revision_conflict"] = "revision_conflict"
    server_entry: MoodSyncResponse


class RevisionConflict(BaseModel):
    """409 body: the server's current entry, for the user to review."""
    detail: RevisionConflictDetail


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
