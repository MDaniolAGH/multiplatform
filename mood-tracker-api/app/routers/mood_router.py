"""
Mood entry endpoints (CRUD + statistics).

All routes require authentication via a Bearer access token.

Routes:
    POST   /moods              -- create a new mood entry.
    GET    /moods              -- list the user's entries (with optional date filter).
    GET    /moods/stats/summary -- aggregate statistics.
    PUT    /moods/by-client-id/{client_id} -- replay-safe create or update
                                  for offline sync (see app/sync.py).
    GET    /moods/{id}         -- retrieve a single entry.
    PUT    /moods/{id}         -- replace an entry (score and note).
    DELETE /moods/{id}         -- delete an entry.
"""

import uuid
from datetime import date, datetime, time, timedelta, timezone
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Path, Query, Response, status
from pydantic import AfterValidator
from pydantic_core import PydanticCustomError
from sqlalchemy import func
from sqlalchemy.orm import Session

from app import sync
from app.auth import get_current_user
from app.database import get_db
from app.models import MoodEntry, User
from app.schemas import (
    MoodCreate,
    MoodList,
    MoodResponse,
    MoodStats,
    MoodSyncResponse,
    MoodUpsert,
    RevisionConflict,
)

router = APIRouter(prefix="/moods", tags=["Mood Entries"])


# ---------------------------------------------------------------------------
# Date filters: a calendar day or an exact moment with an offset.
# ---------------------------------------------------------------------------

def _parse_time_bound(value: str) -> date | datetime:
    """
    Parse a `date_from` / `date_to` query value.

    - `YYYY-MM-DD` is a calendar day in UTC.
    - Anything longer must be an ISO 8601 date-time WITH an offset
      (`Z` or e.g. `+01:00`); it is converted to UTC. A date-time
      without an offset is rejected, because the server cannot know
      which time zone the client meant.
    """
    try:
        if len(value) == 10:
            return date.fromisoformat(value)
        moment = datetime.fromisoformat(value)
    except ValueError:
        moment = None
    if moment is None or moment.tzinfo is None:
        raise PydanticCustomError(
            "invalid_time_bound",
            "Use YYYY-MM-DD (a UTC day) or an ISO 8601 date-time with an "
            "offset, e.g. 2026-12-07T10:00:00Z or 2026-12-07T11:00:00+01:00 "
            "(encode '+' as %2B in a URL)",
        )
    return moment.astimezone(timezone.utc)


TimeBound = Annotated[str, AfterValidator(_parse_time_bound)]


# ---------------------------------------------------------------------------
# Helper: fetch an entry that belongs to the current user, or 404.
# ---------------------------------------------------------------------------

def _get_user_entry(
    entry_id: int,
    user: User,
    db: Session,
) -> MoodEntry:
    """
    Retrieve a mood entry by ID. Raises 404 if not found or if the
    entry belongs to a different user.
    """
    entry = db.query(MoodEntry).filter(MoodEntry.id == entry_id).first()

    if entry is None or entry.user_id != user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Mood entry not found",
        )
    return entry


# ---------------------------------------------------------------------------
# POST /moods
# ---------------------------------------------------------------------------

@router.post(
    "",
    response_model=MoodResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create a mood entry",
)
def create_mood(
    mood_in: MoodCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> MoodEntry:
    """
    Record a new mood entry for the authenticated user.

    - **score**: integer from 1 (very bad) to 10 (excellent).
    - **note**: optional free-text journal note (max 2000 characters).

    The server assigns `id`, `created_at` (the current time, UTC), a
    random UUID `client_id` and `revision` 1.
    """
    entry = MoodEntry(
        user_id=current_user.id,
        score=mood_in.score,
        note=mood_in.note,
    )  # client_id and revision come from the column defaults (models.py)
    db.add(entry)
    db.commit()
    db.refresh(entry)

    return entry


# ---------------------------------------------------------------------------
# GET /moods
# ---------------------------------------------------------------------------

@router.get(
    "",
    response_model=MoodList,
    summary="List mood entries",
)
def list_moods(
    date_from: Annotated[TimeBound | None, Query(
        description="Entries created at or after this moment. YYYY-MM-DD means "
                    "the start of that day in UTC; a date-time needs an offset.",
        examples=["2026-12-01", "2026-12-01T00:00:00+01:00"],
    )] = None,
    date_to: Annotated[TimeBound | None, Query(
        description="Entries created at or before this moment. YYYY-MM-DD "
                    "includes that whole day in UTC; a date-time needs an offset.",
        examples=["2026-12-07", "2026-12-07T23:59:59Z"],
    )] = None,
    skip: int = Query(0, ge=0, description="Number of entries to skip (for pagination)"),
    limit: int = Query(50, ge=1, le=200, description="Max entries to return"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> dict:
    """
    Return the authenticated user's mood entries, newest first.

    Supports optional **date range filtering** and **pagination**.
    `total` is the number of entries that match the filters, before
    `skip` and `limit` are applied.
    """
    query = db.query(MoodEntry).filter(MoodEntry.user_id == current_user.id)

    # Apply optional date filters. All comparisons happen in UTC.
    if isinstance(date_from, datetime):
        query = query.filter(MoodEntry.created_at >= date_from)
    elif date_from is not None:
        # A plain date: from the start of that day (UTC).
        day_start = datetime.combine(date_from, time.min, tzinfo=timezone.utc)
        query = query.filter(MoodEntry.created_at >= day_start)

    if isinstance(date_to, datetime):
        query = query.filter(MoodEntry.created_at <= date_to)
    elif date_to is not None:
        # A plain date: up to the end of that day (UTC), i.e. before the next day.
        next_day = datetime.combine(date_to + timedelta(days=1), time.min, tzinfo=timezone.utc)
        query = query.filter(MoodEntry.created_at < next_day)

    total = query.count()
    entries = (
        query
        .order_by(MoodEntry.created_at.desc(), MoodEntry.id.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )

    return {"entries": entries, "total": total}


# ---------------------------------------------------------------------------
# GET /moods/stats/summary
#
# IMPORTANT: This route must be defined BEFORE /moods/{mood_id}
# so that FastAPI does not interpret "stats" as a mood ID.
# ---------------------------------------------------------------------------

@router.get(
    "/stats/summary",
    response_model=MoodStats,
    summary="Get mood statistics",
)
def mood_stats(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> dict:
    """
    Return aggregate statistics for all mood entries of the
    authenticated user: total count, average (rounded to 2 decimal
    places) / min / max scores, and the `created_at` of the oldest
    (`date_from`) and newest (`date_to`) entries. With no entries, the
    count is 0 and every other field is null.
    """
    base = db.query(MoodEntry).filter(MoodEntry.user_id == current_user.id)

    total = base.count()

    if total == 0:
        return {
            "total_entries": 0,
            "average_score": None,
            "min_score": None,
            "max_score": None,
            "date_from": None,
            "date_to": None,
        }

    stats = db.query(
        func.avg(MoodEntry.score),
        func.min(MoodEntry.score),
        func.max(MoodEntry.score),
        func.min(MoodEntry.created_at),
        func.max(MoodEntry.created_at),
    ).filter(MoodEntry.user_id == current_user.id).one()

    return {
        "total_entries": total,
        "average_score": round(float(stats[0]), 2),
        "min_score": stats[1],
        "max_score": stats[2],
        "date_from": stats[3],
        "date_to": stats[4],
    }


# ---------------------------------------------------------------------------
# PUT /moods/by-client-id/{client_id}  (offline sync, Lecture 7)
# ---------------------------------------------------------------------------

@router.put(
    "/by-client-id/{client_id}",
    response_model=MoodSyncResponse,
    summary="Create or update an entry by its client UUID (replay-safe)",
    responses={
        201: {"model": MoodSyncResponse, "description": "Created with revision 1"},
        404: {"description": "base_revision is not null, but this user has no entry with this client_id"},
        409: {"model": RevisionConflict, "description": "base_revision is not the current revision; nothing applied"},
    },
)
def upsert_mood_by_client_id(
    mood_in: MoodUpsert,
    client_id: uuid.UUID = Path(..., description="The entry's UUID, chosen by the client"),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> Response:
    """
    Idempotent create-or-update for a client that syncs later.

    Processing order:

    1. Authenticate (401).
    2. Validate the path and body (422).
    3. If this user has already sent this `operation_id`, return the
       stored acknowledgement (same status and body); change nothing.
    4. Look up the entry by the user and `client_id`.
    5. No entry: `base_revision` null creates it with revision 1 (201);
       any other `base_revision` gives 404.
    6. `base_revision` equals the entry's revision: apply the change and
       add 1 to the revision (200).
    7. Otherwise 409 `{"detail": {"code": "revision_conflict",
       "server_entry": ...}}`, and nothing is applied. The client
       resolves it with a new `operation_id`.

    The acknowledgement of steps 5 and 6 is stored in the same
    transaction as the change. `created_at` is required to create and
    ignored on updates. Steps 3-7 are in app/sync.py.
    """
    # Canonical form: the same UUID in upper case finds the same entry.
    outcome = sync.apply_operation(db, current_user.id, str(client_id), mood_in)
    return Response(
        content=outcome.body,
        status_code=outcome.status_code,
        media_type="application/json",
    )


# ---------------------------------------------------------------------------
# GET /moods/{mood_id}
# ---------------------------------------------------------------------------

@router.get(
    "/{mood_id}",
    response_model=MoodResponse,
    summary="Get a mood entry by ID",
)
def get_mood(
    mood_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> MoodEntry:
    """
    Retrieve a single mood entry by its ID.

    Returns 404 if the entry does not exist or belongs to another user.
    """
    return _get_user_entry(mood_id, current_user, db)


# ---------------------------------------------------------------------------
# PUT /moods/{mood_id}
# ---------------------------------------------------------------------------

@router.put(
    "/{mood_id}",
    response_model=MoodResponse,
    summary="Update a mood entry",
)
def update_mood(
    mood_id: int,
    mood_in: MoodCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> MoodEntry:
    """
    Replace the score and note of an existing mood entry.

    The body has the same shape as for POST: `score` is required, and an
    omitted `note` is stored as null. `created_at` does not change;
    `revision` goes up by one.

    Returns 404 if the entry does not exist or belongs to another user.
    """
    entry = _get_user_entry(mood_id, current_user, db)

    entry.score = mood_in.score
    entry.note = mood_in.note
    # Computed by the database (SET revision = revision + 1), so two
    # concurrent PUTs cannot both produce the same revision number.
    entry.revision = MoodEntry.revision + 1
    # This revision was not produced by a sync operation.
    entry.last_operation_id = None

    db.commit()
    db.refresh(entry)

    return entry


# ---------------------------------------------------------------------------
# DELETE /moods/{mood_id}
# ---------------------------------------------------------------------------

@router.delete(
    "/{mood_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete a mood entry",
)
def delete_mood(
    mood_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user),
) -> None:
    """
    Permanently delete a mood entry.

    Returns 404 if the entry does not exist or belongs to another user.
    """
    entry = _get_user_entry(mood_id, current_user, db)

    db.delete(entry)
    db.commit()
