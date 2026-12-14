"""
SQLAlchemy ORM models.

Each class maps to a table in the database. SQLAlchemy creates the
tables automatically when `Base.metadata.create_all()` is called at
application startup (see main.py). There are no migrations: after a
change to these models, delete the database file to recreate it.
"""

from datetime import datetime, timezone

from sqlalchemy import (
    Column,
    DateTime,
    ForeignKey,
    Integer,
    String,
    Text,
)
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


class MoodEntry(Base):
    """
    A single mood journal entry belonging to a user.

    Columns:
        id         -- primary key, auto-incremented.
        user_id    -- foreign key to `users.id`.
        score      -- integer from 1 (very bad) to 10 (excellent).
        note       -- optional free-text note.
        created_at -- when the server stored the entry (UTC).
    """

    __tablename__ = "mood_entries"

    id: int = Column(Integer, primary_key=True, index=True)
    user_id: int = Column(
        Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    score: int = Column(Integer, nullable=False)
    note: str | None = Column(Text, nullable=True)
    created_at: datetime = Column(UTCDateTime, default=utc_now, nullable=False)

    # Back-reference to the owning user.
    owner = relationship("User", back_populates="mood_entries")
