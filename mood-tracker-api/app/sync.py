"""
Replay-safe upsert for offline sync: PUT /moods/by-client-id/{client_id}.

A phone that records entries offline sends them later as *operations*.
Each operation has its own UUID (`operation_id`), chosen by the phone and
kept when the same operation is sent again. A timeout does not tell the
phone whether the server applied the operation, so it sends it again;
the server must then answer as before instead of applying it twice.

Processing order (README.md, "Offline sync"):

    1. Authenticate (401)                      -- get_current_user, in the route
    2. Validate (422)                          -- schemas.MoodUpsert, in the route
    3. operation_id already recorded for this user:
       return the stored acknowledgement (same status and body), change nothing
    4. look up the entry by (user, client_id)
    5. no entry:  base_revision null  -> create with revision 1, 201
                  base_revision set   -> 404
    6. entry and base_revision == its revision -> apply, revision + 1, 200
    7. otherwise -> 409 with the server's entry, apply nothing

Steps 5 and 6 store the acknowledgement (status and exact JSON body) in
the SAME transaction as the change: either both are saved or neither.
A 404 or 409 is not an applied operation and is not stored.

Two requests can race between the checks (steps 3-4) and the write.
The database refuses the loser: UNIQUE(user_id, client_id) for two
creates, UNIQUE(user_id, operation_id) for the same operation, and
"UPDATE ... WHERE revision = base_revision" for two updates. The loser
rolls back and starts again from step 3, which now sees the winner's
committed result (a stored acknowledgement, a 409 or a 404).
"""

import json
from dataclasses import dataclass

from sqlalchemy import update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models import AppliedOperation, MoodEntry
from app.schemas import MoodSyncResponse, MoodUpsert

# Each attempt that loses a race sees the winner's committed result, so
# one repeat normally settles it; the limit only guards against a loop.
MAX_ATTEMPTS = 3

NOT_FOUND_DETAIL = "Mood entry not found"


@dataclass(frozen=True)
class SyncOutcome:
    """The HTTP status and exact JSON body to return."""
    status_code: int
    body: str


class _RevisionChanged(Exception):
    """Another request changed the entry between our read and our update."""


def to_json(content: object) -> str:
    """Serialise like FastAPI's JSONResponse (compact, UTF-8)."""
    return json.dumps(content, ensure_ascii=False, allow_nan=False, separators=(",", ":"))


def entry_body(entry: MoodEntry) -> dict:
    """The entry as in a 200 response (datetimes in UTC with 'Z')."""
    return MoodSyncResponse(
        id=entry.id,
        client_id=entry.client_id,
        revision=entry.revision,
        operation_id=entry.last_operation_id,
        score=entry.score,
        note=entry.note,
        created_at=entry.created_at,
    ).model_dump(mode="json")


def find_entry(db: Session, user_id: int, client_id: str) -> MoodEntry | None:
    """Step 4. Always filtered by the user: another user's client_id is unknown here."""
    return (
        db.query(MoodEntry)
        .filter(MoodEntry.user_id == user_id, MoodEntry.client_id == client_id)
        .one_or_none()
    )


def apply_operation(db: Session, user_id: int, client_id: str, op: MoodUpsert) -> SyncOutcome:
    """
    Steps 3-7 for an authenticated user and a validated body.

    `client_id` must be in canonical form (str(uuid.UUID(...))), so that
    the same UUID written in upper case finds the same entry.
    """
    for attempt in range(1, MAX_ATTEMPTS + 1):
        try:
            return _apply_once(db, user_id, client_id, op)
        except (IntegrityError, _RevisionChanged):
            # Lost a race: nothing of ours was saved. Start again from step 3.
            db.rollback()
            if attempt == MAX_ATTEMPTS:
                raise
    raise AssertionError("unreachable")


def _apply_once(db: Session, user_id: int, client_id: str, op: MoodUpsert) -> SyncOutcome:
    operation_id = str(op.operation_id)

    # Step 3: an operation this user has already recorded is answered from
    # the stored acknowledgement, even if the entry has changed since.
    stored = (
        db.query(AppliedOperation)
        .filter(
            AppliedOperation.user_id == user_id,
            AppliedOperation.operation_id == operation_id,
        )
        .one_or_none()
    )
    if stored is not None:
        return SyncOutcome(stored.response_status, stored.response_body)

    # Step 4.
    entry = find_entry(db, user_id, client_id)

    if entry is None:
        # Step 5.
        if op.base_revision is not None:
            return SyncOutcome(404, to_json({"detail": NOT_FOUND_DETAIL}))
        entry = MoodEntry(
            user_id=user_id,
            client_id=client_id,
            revision=1,
            last_operation_id=operation_id,
            score=op.score,
            note=op.note,
            created_at=op.created_at,  # the client's time, already in UTC
        )
        db.add(entry)
        db.flush()  # IntegrityError if a concurrent create of this client_id won
        status_code = 201

    elif op.base_revision == entry.revision:
        # Step 6. The revision condition is part of the UPDATE itself, so
        # two updates from the same base cannot both succeed.
        # created_at is never changed by an update.
        result = db.execute(
            update(MoodEntry)
            .where(MoodEntry.id == entry.id, MoodEntry.revision == op.base_revision)
            .values(
                score=op.score,
                note=op.note,
                revision=MoodEntry.revision + 1,
                last_operation_id=operation_id,
            )
            .execution_options(synchronize_session=False)
        )
        if result.rowcount != 1:
            raise _RevisionChanged
        db.refresh(entry)
        status_code = 200

    else:
        # Step 7: a stale base_revision, or a create for an entry that exists.
        conflict = {"code": "revision_conflict", "server_entry": entry_body(entry)}
        return SyncOutcome(409, to_json({"detail": conflict}))

    # The acknowledgement is stored in the same transaction as the change.
    body = to_json(entry_body(entry))
    db.add(AppliedOperation(
        user_id=user_id,
        operation_id=operation_id,
        client_id=client_id,
        response_status=status_code,
        response_body=body,
    ))
    db.commit()  # IntegrityError if a concurrent request recorded this operation_id
    return SyncOutcome(status_code, body)
