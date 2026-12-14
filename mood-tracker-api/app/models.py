"""
SQLAlchemy ORM models.

Each class maps to a table in the database. SQLAlchemy creates the
tables automatically when `Base.metadata.create_all()` is called at
application startup (see main.py). `create_all` never changes a table
that already exists, and there are no migrations: after a change to
these models, delete the database file to recreate it (README.md,
"Database schema changes"). `check_schema()` at the end of this file
stops the server with that instruction when it finds an older file.
"""

import os
import uuid
from datetime import datetime, timezone

from sqlalchemy import (
    Column,
    DateTime,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
    inspect,
)
from sqlalchemy.engine import Engine
from sqlalchemy.orm import relationship
from sqlalchemy.types import TypeDecorator

from app.database import Base


def utc_now() -> datetime:
    """Return the current time as a timezone-aware UTC datetime."""
    return datetime.now(timezone.utc)


class UTCDateTime(TypeDecorator):
    """
    A DateTime column that always stores and returns UTC.

    SQLite has no date-time type with a time zone. SQLAlchemy's plain
    `DateTime` silently drops the offset of an aware datetime, so
    10:00+01:00 would be stored as 10:00 and read back as 10:00 with no
    offset (wrong by an hour). This type makes the rule explicit:

    - on the way in, an aware datetime is converted to UTC and stored
      without an offset; a naive datetime is refused, because we cannot
      know which time zone it was meant in;
    - on the way out, the stored value is marked as UTC again.

    The same conversion applies to values used in query filters, such as
    `MoodEntry.created_at >= some_datetime`.
    """

    impl = DateTime
    cache_ok = True

    def process_bind_param(self, value, dialect):
        if value is None:
            return None
        if value.tzinfo is None:
            raise ValueError(
                "Naive datetime given to a UTCDateTime column; "
                "use an aware datetime such as datetime.now(timezone.utc)."
            )
        return value.astimezone(timezone.utc).replace(tzinfo=None)

    def process_result_value(self, value, dialect):
        if value is None:
            return None
        return value.replace(tzinfo=timezone.utc)


class User(Base):
    """
    Represents a registered user.

    Columns:
        id              -- primary key, auto-incremented.
        email           -- unique email address used for login.
        username        -- display name (unique).
        hashed_password -- bcrypt hash; the plain-text password is
                           never stored.
        created_at      -- timestamp of registration (UTC).
    """

    __tablename__ = "users"

    id: int = Column(Integer, primary_key=True, index=True)
    email: str = Column(String(255), unique=True, index=True, nullable=False)
    username: str = Column(String(100), unique=True, index=True, nullable=False)
    hashed_password: str = Column(String(255), nullable=False)
    created_at: datetime = Column(UTCDateTime, default=utc_now, nullable=False)

    # One-to-many relationship: a user has many mood entries.
    mood_entries = relationship(
        "MoodEntry", back_populates="owner", cascade="all, delete-orphan"
    )


def new_client_id() -> str:
    """A random UUID in its canonical text form, e.g. '0e7a1d2c-8b1f-4c1e-9f00-5d6b3a2e4f10'."""
    return str(uuid.uuid4())


class MoodEntry(Base):
    """
    A single mood journal entry belonging to a user.

    Columns:
        id                -- primary key, auto-incremented (the server's ID).
        user_id           -- foreign key to `users.id`.
        client_id         -- UUID that identifies the entry across devices
                             and retries. A client chooses it before the
                             first upload (PUT /moods/by-client-id/...);
                             POST /moods and the seed script generate one.
                             Unique per user, not globally.
        revision          -- 1 when created, +1 on every change. A client
                             sends the revision it last saw as
                             `base_revision`; a mismatch is a conflict.
        last_operation_id -- the sync operation that produced the current
                             revision, or NULL if POST /moods,
                             PUT /moods/{id} or the seed script did.
        score             -- integer from 1 (very bad) to 10 (excellent).
        note              -- optional free-text note.
        created_at        -- when the entry was recorded (UTC): the client's
                             time for a sync create, otherwise the time the
                             server stored it. Never changes afterwards.
    """

    __tablename__ = "mood_entries"
    __table_args__ = (
        # Object-level authorisation: two users may use the same client_id
        # without seeing or changing each other's entries.
        UniqueConstraint("user_id", "client_id", name="uq_mood_entries_user_id_client_id"),
    )

    id: int = Column(Integer, primary_key=True, index=True)
    user_id: int = Column(
        Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    client_id: str = Column(String(36), nullable=False, default=new_client_id)
    revision: int = Column(Integer, nullable=False, default=1)
    last_operation_id: str | None = Column(String(36), nullable=True)
    score: int = Column(Integer, nullable=False)
    note: str | None = Column(Text, nullable=True)
    created_at: datetime = Column(UTCDateTime, default=utc_now, nullable=False)

    # Back-reference to the owning user.
    owner = relationship("User", back_populates="mood_entries")


class AppliedOperation(Base):
    """
    The stored acknowledgement of one applied sync operation.

    PUT /moods/by-client-id/{client_id} writes one row in the same
    transaction as the change it acknowledges, so either both are saved
    or neither is. When a client sends the same `operation_id` again (for
    example after a timeout hid the first response), the server returns
    this stored response instead of applying the change twice.

    Conflicts (409) and unknown entries (404) are not applied operations
    and are not stored. Rows are kept for the life of the database file;
    a production service keeps them at least as long as a client may
    retry. There is no foreign key to mood_entries: the acknowledgement
    stays valid after its entry is deleted.

    Columns:
        id              -- primary key, auto-incremented.
        user_id         -- foreign key to `users.id`.
        operation_id    -- the client's UUID for this operation; unique per user.
        client_id       -- the entry the operation was sent for.
        response_status -- 201 (created) or 200 (updated).
        response_body   -- the exact JSON body that was returned.
        applied_at      -- when the server applied the operation (UTC).
    """

    __tablename__ = "applied_operations"
    __table_args__ = (
        UniqueConstraint("user_id", "operation_id", name="uq_applied_operations_user_id_operation_id"),
    )

    id: int = Column(Integer, primary_key=True)
    user_id: int = Column(
        Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    operation_id: str = Column(String(36), nullable=False)
    client_id: str = Column(String(36), nullable=False)
    response_status: int = Column(Integer, nullable=False)
    response_body: str = Column(Text, nullable=False)
    applied_at: datetime = Column(UTCDateTime, default=utc_now, nullable=False)


# ---------------------------------------------------------------------------
# Startup check: is the database file older than these models?
# ---------------------------------------------------------------------------

class OutdatedSchemaError(RuntimeError):
    """The database file lacks columns that the models above define."""


def check_schema(bind: Engine) -> None:
    """
    Raise OutdatedSchemaError if an existing table lacks a model column.

    `create_all` adds missing tables but never adds columns to an existing
    one, so a database file created by an older version of this server
    would only fail later, on the first request that uses a new column.
    Call this BEFORE `create_all`, so that an old file is left untouched.
    A new (empty) database passes.
    """
    inspector = inspect(bind)
    existing_tables = set(inspector.get_table_names())
    problems = []
    for table in Base.metadata.sorted_tables:
        if table.name not in existing_tables:
            continue
        present = {column["name"] for column in inspector.get_columns(table.name)}
        missing = [column.name for column in table.columns if column.name not in present]
        if missing:
            problems.append(f"  - table {table.name} has no column(s) {', '.join(missing)}")
    if not problems:
        return

    path = bind.url.database or "mood_tracker.db"
    raise OutdatedSchemaError(
        f"The database file {os.path.abspath(path)} was created by an older "
        "version of this server:\n"
        + "\n".join(problems) + "\n"
        "create_all never changes an existing table, so reset the database "
        "(this deletes every account, entry and stored acknowledgement in it):\n"
        "  1. Stop the server (Ctrl+C in its terminal).\n"
        f"  2. Delete the file:            rm {path}\n"
        "  3. Start the server again:     uvicorn app.main:app --reload\n"
        "  4. Re-create the demo account: "
        "SEED_PASSWORD='choose-a-password' python -m app.seed --email demo@example.com\n"
        "README.md, \"Database schema changes\", has the same steps for Windows."
    )
