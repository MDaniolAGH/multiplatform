"""
PUT /moods/by-client-id/{client_id}: the replay-safe upsert for offline sync.

The scenarios follow the Lecture 7 contract: create, replay, update with
the current revision, stale revision (409), an update sent after its
create's acknowledgement, a date-time without an offset (422), 'Z' on
every returned date-time, and two-user isolation. The L06 compatibility
regression is in test_l06_compatibility.py.
"""

import uuid
from contextlib import contextmanager
from datetime import datetime, timedelta

import pytest
from sqlalchemy import event, text
from sqlalchemy.exc import IntegrityError

import app.sync
from app.models import AppliedOperation, MoodEntry
from app.schemas import MoodUpsert

RECORDED_AT = "2026-12-10T07:45:00Z"  # when the user recorded the entry, offline


def new_id() -> str:
    return str(uuid.uuid4())


def sync_put(client, headers, client_id, operation_id, base_revision, score=7,
             note="Synthetic offline note", created_at=RECORDED_AT):
    body = {
        "operation_id": operation_id,
        "base_revision": base_revision,
        "score": score,
        "note": note,
        "created_at": created_at,
    }
    return client.put(f"/moods/by-client-id/{client_id}", json=body, headers=headers)


def counts(db):
    """(entries, stored acknowledgements) committed in the database."""
    return db.query(MoodEntry).count(), db.query(AppliedOperation).count()


@pytest.fixture
def created(client, auth_headers):
    """An entry created through the sync route: (client_id, acknowledgement body)."""
    client_id = new_id()
    response = sync_put(client, auth_headers, client_id, new_id(), None, score=6, note="Before")
    assert response.status_code == 201, response.text
    return client_id, response.json()


# ---------------------------------------------------------------------------
# Create
# ---------------------------------------------------------------------------

def test_create_returns_201_with_the_acknowledgement(client, auth_headers, db):
    client_id, operation_id = new_id(), new_id()
    response = sync_put(client, auth_headers, client_id, operation_id, None, score=8, note="Lab went well")

    assert response.status_code == 201
    body = response.json()
    assert list(body) == ["id", "client_id", "revision", "operation_id", "score", "note", "created_at"]
    assert isinstance(body["id"], int)
    assert body == {
        "id": body["id"],
        "client_id": client_id,
        "revision": 1,
        "operation_id": operation_id,
        "score": 8,
        "note": "Lab went well",
        "created_at": RECORDED_AT,  # the client's time, not the time of the upload
    }
    assert counts(db) == (1, 1)

    # The other routes see the same entry, with client_id and revision.
    entry = client.get(f"/moods/{body['id']}", headers=auth_headers).json()
    assert entry == {k: v for k, v in body.items() if k != "operation_id"}


def test_create_without_a_note(client, auth_headers):
    body = {"operation_id": new_id(), "base_revision": None, "score": 5, "created_at": RECORDED_AT}
    response = client.put(f"/moods/by-client-id/{new_id()}", json=body, headers=auth_headers)
    assert response.status_code == 201
    assert response.json()["note"] is None


# ---------------------------------------------------------------------------
# Replay of the same operation
# ---------------------------------------------------------------------------

def test_replaying_a_create_returns_the_same_status_and_body_with_one_row(client, auth_headers, db):
    client_id, operation_id = new_id(), new_id()
    first = sync_put(client, auth_headers, client_id, operation_id, None)
    # The phone timed out before it saw `first`, so it sends the same operation again.
    again = sync_put(client, auth_headers, client_id, operation_id, None)

    assert again.status_code == first.status_code == 201
    assert again.content == first.content  # byte for byte
    assert counts(db) == (1, 1)
    assert client.get("/moods", headers=auth_headers).json()["total"] == 1


def test_replaying_an_update_does_not_apply_it_twice(client, auth_headers, db, created):
    client_id, _ = created
    operation_id = new_id()
    first = sync_put(client, auth_headers, client_id, operation_id, 1, score=9)
    again = sync_put(client, auth_headers, client_id, operation_id, 1, score=9)

    assert again.status_code == first.status_code == 200
    assert again.content == first.content
    assert again.json()["revision"] == 2  # not 3
    assert counts(db) == (1, 2)


def test_replay_returns_the_stored_acknowledgement_after_later_changes(client, auth_headers, db):
    client_id, create_op = new_id(), new_id()
    first = sync_put(client, auth_headers, client_id, create_op, None, score=6)
    sync_put(client, auth_headers, client_id, new_id(), 1, score=9)

    # A late resend of the create, even with a different body, changes nothing.
    again = sync_put(client, auth_headers, client_id, create_op, None, score=1, note="Different")
    assert again.status_code == 201
    assert again.content == first.content
    current = client.get(f"/moods/{first.json()['id']}", headers=auth_headers).json()
    assert (current["revision"], current["score"]) == (2, 9)
    assert counts(db) == (1, 2)


# ---------------------------------------------------------------------------
# Update with the current base revision
# ---------------------------------------------------------------------------

def test_update_with_the_current_base_revision(client, auth_headers, db, created):
    client_id, ack = created
    operation_id = new_id()
    response = sync_put(
        client, auth_headers, client_id, operation_id, 1, score=9, note="After",
        created_at="2030-01-01T00:00:00Z",  # ignored: created_at never changes
    )

    assert response.status_code == 200
    assert response.json() == {
        **ack,
        "revision": 2,
        "operation_id": operation_id,
        "score": 9,
        "note": "After",
    }
    assert counts(db) == (1, 2)


def test_update_without_created_at_is_accepted(client, auth_headers, created):
    client_id, ack = created
    body = {"operation_id": new_id(), "base_revision": 1, "score": 3, "note": None}
    response = client.put(f"/moods/by-client-id/{client_id}", json=body, headers=auth_headers)
    assert response.status_code == 200
    assert response.json()["created_at"] == ack["created_at"]


def test_the_same_uuid_in_upper_case_finds_the_same_entry(client, auth_headers, db, created):
    client_id, ack = created
    response = sync_put(client, auth_headers, client_id.upper(), new_id().upper(), 1, score=4)
    assert response.status_code == 200
    assert response.json()["id"] == ack["id"]
    assert response.json()["client_id"] == client_id  # canonical lower-case form
    assert counts(db) == (1, 2)


# ---------------------------------------------------------------------------
# Stale base revision: 409 with the server's entry
# ---------------------------------------------------------------------------

def test_stale_base_revision_is_409_with_the_server_entry(client, auth_headers, db, created):
    client_id, _ = created
    # Device A updates revision 1 -> 2.
    newer = sync_put(client, auth_headers, client_id, new_id(), 1, score=9, note="From device A")
    assert newer.status_code == 200

    # Device B still has revision 1.
    stale_op = new_id()
    response = sync_put(client, auth_headers, client_id, stale_op, 1, score=2, note="From device B")
    assert response.status_code == 409
    assert response.json() == {
        "detail": {"code": "revision_conflict", "server_entry": newer.json()},
    }

    # Nothing was applied and nothing was stored for the conflicting operation.
    entry = client.get(f"/moods/{newer.json()['id']}", headers=auth_headers).json()
    assert (entry["revision"], entry["note"]) == (2, "From device A")
    assert counts(db) == (1, 2)
    again = sync_put(client, auth_headers, client_id, stale_op, 1, score=2, note="From device B")
    assert again.status_code == 409

    # The client resolves it with a NEW operation ID and the server's revision.
    resolved = sync_put(client, auth_headers, client_id, new_id(), 2, score=2, note="Kept B")
    assert resolved.status_code == 200
    assert resolved.json()["revision"] == 3


def test_a_second_create_for_an_existing_client_id_is_409(client, auth_headers, db, created):
    client_id, ack = created
    response = sync_put(client, auth_headers, client_id, new_id(), None, score=1)
    assert response.status_code == 409
    assert response.json()["detail"]["server_entry"] == ack
    assert counts(db) == (1, 1)


def test_a_base_revision_the_server_never_issued_is_409(client, auth_headers, created):
    client_id, _ = created
    response = sync_put(client, auth_headers, client_id, new_id(), 5)
    assert response.status_code == 409
    assert response.json()["detail"]["server_entry"]["revision"] == 1


def test_put_by_id_makes_a_sync_update_stale(client, auth_headers, created):
    client_id, ack = created
    # An L06 client replaces the entry through PUT /moods/{id}: revision 2.
    assert client.put(f"/moods/{ack['id']}", json={"score": 10}, headers=auth_headers).status_code == 200

    response = sync_put(client, auth_headers, client_id, new_id(), 1)
    assert response.status_code == 409
    server_entry = response.json()["detail"]["server_entry"]
    assert (server_entry["revision"], server_entry["score"]) == (2, 10)
    # That revision was not produced by a sync operation.
    assert server_entry["operation_id"] is None


# ---------------------------------------------------------------------------
# An update queued before its create was acknowledged
# ---------------------------------------------------------------------------

def test_update_sent_after_its_creates_acknowledgement(client, auth_headers, db):
    # Offline, the user records an entry and then edits it: two queued operations.
    client_id, create_op, edit_op = new_id(), new_id(), new_id()

    # The create reaches the server, but the response is lost (timeout).
    sync_put(client, auth_headers, client_id, create_op, None, score=4, note="First thought")
    # The worker resends the create and now sees the acknowledgement.
    ack = sync_put(client, auth_headers, client_id, create_op, None, score=4, note="First thought")
    assert ack.status_code == 201

    # The edit's base_revision is read at send time: the revision the create returned.
    edit = sync_put(client, auth_headers, client_id, edit_op, ack.json()["revision"],
                    score=6, note="Second thought")
    assert edit.status_code == 200
    assert edit.json() == {
        **ack.json(), "revision": 2, "operation_id": edit_op, "score": 6, "note": "Second thought",
    }
    assert counts(db) == (1, 2)


def test_update_for_an_unknown_client_id_is_404_and_not_stored(client, auth_headers, db):
    client_id, edit_op = new_id(), new_id()
    response = sync_put(client, auth_headers, client_id, edit_op, 1)
    assert response.status_code == 404
    assert response.json() == {"detail": "Mood entry not found"}
    assert counts(db) == (0, 0)

    # A 404 is not an applied operation: after the create, the same edit is applied.
    assert sync_put(client, auth_headers, client_id, new_id(), None).status_code == 201
    assert sync_put(client, auth_headers, client_id, edit_op, 1).status_code == 200


# ---------------------------------------------------------------------------
# Validation (422) and time zones
# ---------------------------------------------------------------------------

@pytest.mark.parametrize(
    "created_at",
    [
        "2026-12-10T07:45:00",   # no offset: which time zone?
        "2026-12-10",            # a date, not a date-time
        "yesterday",
        1765352700,              # a Unix timestamp is not ISO 8601
    ],
)
def test_created_at_without_an_offset_is_422(client, auth_headers, db, created_at):
    response = sync_put(client, auth_headers, new_id(), new_id(), None, created_at=created_at)
    assert response.status_code == 422
    (error,) = response.json()["detail"]
    assert error["loc"] == ["body", "created_at"]
    assert error["type"] == "datetime_without_offset"
    assert counts(db) == (0, 0)


def test_created_at_without_an_offset_is_422_on_updates_too(client, auth_headers, created):
    client_id, _ = created
    response = sync_put(client, auth_headers, client_id, new_id(), 1, created_at="2026-12-10T07:45:00")
    assert response.status_code == 422


def test_create_without_created_at_is_422(client, auth_headers, db):
    body = {"operation_id": new_id(), "base_revision": None, "score": 5}
    response = client.put(f"/moods/by-client-id/{new_id()}", json=body, headers=auth_headers)
    assert response.status_code == 422
    (error,) = response.json()["detail"]
    assert (error["loc"], error["type"]) == (["body", "created_at"], "missing")
    assert counts(db) == (0, 0)


def test_an_offset_is_converted_to_utc_before_storing(client, auth_headers, db):
    response = sync_put(client, auth_headers, new_id(), new_id(), None,
                        created_at="2026-12-10T08:45:00+01:00")
    assert response.status_code == 201
    assert response.json()["created_at"] == "2026-12-10T07:45:00Z"
    stored = db.execute(text("SELECT created_at FROM mood_entries")).scalar_one()
    assert stored.startswith("2026-12-10 07:45:00")  # UTC wall time, no offset


@pytest.mark.parametrize(
    "change, field",
    [
        ({"operation_id": "not-a-uuid"}, "operation_id"),
        ({"operation_id": None}, "operation_id"),
        ({"base_revision": 0}, "base_revision"),
        ({"base_revision": "two"}, "base_revision"),
        ({"score": 11}, "score"),
        ({"score": None}, "score"),
        ({"note": "x" * 2001}, "note"),
    ],
)
def test_invalid_bodies_are_422(client, auth_headers, db, change, field):
    body = {"operation_id": new_id(), "base_revision": None, "score": 5, "created_at": RECORDED_AT}
    body.update(change)
    response = client.put(f"/moods/by-client-id/{new_id()}", json=body, headers=auth_headers)
    assert response.status_code == 422
    assert response.json()["detail"][0]["loc"] == ["body", field]
    assert counts(db) == (0, 0)


@pytest.mark.parametrize("field", ["operation_id", "base_revision", "score"])
def test_required_fields(client, auth_headers, field):
    body = {"operation_id": new_id(), "base_revision": None, "score": 5, "created_at": RECORDED_AT}
    del body[field]
    response = client.put(f"/moods/by-client-id/{new_id()}", json=body, headers=auth_headers)
    assert response.status_code == 422
    assert response.json()["detail"][0]["loc"] == ["body", field]


def test_client_id_must_be_a_uuid(client, auth_headers):
    response = sync_put(client, auth_headers, "entry-1", new_id(), None)
    assert response.status_code == 422
    assert response.json()["detail"][0]["loc"] == ["path", "client_id"]


def test_authentication_comes_before_validation(client):
    # Step 1 before step 2: no token is 401 even when the body is invalid.
    response = client.put(f"/moods/by-client-id/{new_id()}", json={"score": 99})
    assert response.status_code == 401
    assert response.json() == {"detail": "Not authenticated"}
    response = client.put(
        "/moods/by-client-id/not-a-uuid", json={}, headers={"Authorization": "Bearer not-a-token"}
    )
    assert response.status_code == 401
    assert response.json() == {"detail": "Could not validate credentials"}


# ---------------------------------------------------------------------------
# 'Z' on every returned date-time
# ---------------------------------------------------------------------------

def _datetimes(value):
    """Every value under a created_at / date_from / date_to key, at any depth."""
    if isinstance(value, dict):
        for key, item in value.items():
            if key in {"created_at", "date_from", "date_to"} and item is not None:
                yield item
            else:
                yield from _datetimes(item)
    elif isinstance(value, list):
        for item in value:
            yield from _datetimes(item)


def test_every_returned_datetime_ends_with_z(client, auth_headers):
    client_id, create_op = new_id(), new_id()
    responses = [
        sync_put(client, auth_headers, client_id, create_op, None, created_at="2026-12-10T09:45:00+02:00"),
        sync_put(client, auth_headers, client_id, create_op, None, created_at="2026-12-10T09:45:00+02:00"),
        sync_put(client, auth_headers, client_id, new_id(), 1, created_at="2026-12-10T02:45:00-05:00"),
        sync_put(client, auth_headers, client_id, new_id(), 1),  # 409
    ]
    posted = client.post("/moods", json={"score": 5}, headers=auth_headers)
    entry_id = posted.json()["id"]
    responses += [
        posted,
        client.put(f"/moods/{entry_id}", json={"score": 6}, headers=auth_headers),
        client.get(f"/moods/{entry_id}", headers=auth_headers),
        client.get("/moods", headers=auth_headers),
        client.get("/moods/stats/summary", headers=auth_headers),
        client.get("/auth/me", headers=auth_headers),
    ]
    assert [r.status_code for r in responses] == [201, 201, 200, 409, 201, 200, 200, 200, 200, 200]

    stamps = [stamp for r in responses for stamp in _datetimes(r.json())]
    assert len(stamps) >= 12
    for stamp in stamps:
        assert stamp.endswith("Z"), stamp
        assert datetime.fromisoformat(stamp).utcoffset() == timedelta(0)
    assert responses[0].json()["created_at"] == "2026-12-10T07:45:00Z"


# ---------------------------------------------------------------------------
# Two users (object-level authorisation, OWASP API1)
# ---------------------------------------------------------------------------

def test_another_users_client_id_behaves_as_unknown(client, auth_headers, other_headers, created):
    client_id, ala_ack = created  # Ala's entry

    # Bob cannot update it: for him the client_id is unknown.
    response = sync_put(client, other_headers, client_id, new_id(), 1, score=1, note="Bob was here")
    assert response.status_code == 404
    assert response.json() == {"detail": "Mood entry not found"}

    # Bob may use the same client_id for his own entry (unique per user).
    response = sync_put(client, other_headers, client_id, new_id(), None, score=2, note="Bob's entry")
    assert response.status_code == 201
    bob_entry = response.json()
    assert bob_entry["id"] != ala_ack["id"]
    assert (bob_entry["revision"], bob_entry["note"]) == (1, "Bob's entry")

    # Ala's entry is unchanged and each user lists only their own entry.
    assert client.get(f"/moods/{ala_ack['id']}", headers=auth_headers).json()["note"] == "Before"
    assert [e["id"] for e in client.get("/moods", headers=auth_headers).json()["entries"]] == [ala_ack["id"]]
    assert [e["id"] for e in client.get("/moods", headers=other_headers).json()["entries"]] == [bob_entry["id"]]


def test_replaying_another_users_operation_id_never_returns_their_acknowledgement(
    client, auth_headers, other_headers, db
):
    ala_client_id, operation_id = new_id(), new_id()
    ala_ack = sync_put(client, auth_headers, ala_client_id, operation_id, None, note="Ala's private note")
    assert ala_ack.status_code == 201

    # Bob sends Ala's operation_id for Ala's client_id: not her acknowledgement, a 404.
    response = sync_put(client, other_headers, ala_client_id, operation_id, 1)
    assert response.status_code == 404
    assert "Ala's private note" not in response.text

    # Bob sends the same operation_id for his own entry: a new operation of his.
    bob_client_id = new_id()
    response = sync_put(client, other_headers, bob_client_id, operation_id, None, note="Bob's note")
    assert response.status_code == 201
    assert response.json()["client_id"] == bob_client_id
    assert response.json()["note"] == "Bob's note"
    assert "Ala's private note" not in response.text

    # Both acknowledgements exist side by side; each replay returns its owner's.
    assert counts(db) == (2, 2)
    assert sync_put(client, auth_headers, ala_client_id, operation_id, None).content == ala_ack.content
    assert sync_put(client, other_headers, bob_client_id, operation_id, None).json()["note"] == "Bob's note"


# ---------------------------------------------------------------------------
# One transaction: the change and its acknowledgement
# ---------------------------------------------------------------------------

@contextmanager
def acknowledgement_insert_fails():
    """Make the INSERT of the acknowledgement fail, after the change was written."""
    def fail(mapper, connection, target):
        raise RuntimeError("simulated failure while storing the acknowledgement")
    event.listen(AppliedOperation, "before_insert", fail)
    try:
        yield
    finally:
        event.remove(AppliedOperation, "before_insert", fail)


def test_a_create_is_not_saved_without_its_acknowledgement(client, auth_headers, db):
    with acknowledgement_insert_fails(), pytest.raises(RuntimeError, match="simulated failure"):
        sync_put(client, auth_headers, new_id(), new_id(), None)
    assert counts(db) == (0, 0)


def test_an_update_is_not_saved_without_its_acknowledgement(client, auth_headers, db, created):
    client_id, ack = created
    with acknowledgement_insert_fails(), pytest.raises(RuntimeError, match="simulated failure"):
        sync_put(client, auth_headers, client_id, new_id(), 1, score=10)
    assert client.get(f"/moods/{ack['id']}", headers=auth_headers).json() == {
        k: v for k, v in ack.items() if k != "operation_id"
    }
    assert counts(db) == (1, 1)


# ---------------------------------------------------------------------------
# Races: another request commits between our checks and our write
# ---------------------------------------------------------------------------

@pytest.fixture
def user_id(client, auth_headers):
    return client.get("/auth/me", headers=auth_headers).json()["id"]


@pytest.fixture
def interleave(monkeypatch, session_factory):
    """
    Run `competing(session)` in another session, committed, right after
    the request under test has looked up the entry (step 4) and before it
    writes. `stale` decides what the request then sees: "old" keeps the
    entry as it was read, "none" pretends there was no entry yet.
    """
    original = app.sync.find_entry

    def setup(competing, stale="old"):
        state = {"lookups": 0, "competing": False}

        def find_entry(db, user_id, client_id):
            if state["competing"]:  # the competing request's own lookup
                return original(db, user_id, client_id)
            state["lookups"] += 1
            entry = original(db, user_id, client_id)
            if state["lookups"] == 1:
                state["competing"] = True
                other = session_factory()
                try:
                    competing(other)
                finally:
                    other.close()
                    state["competing"] = False
                return None if stale == "none" else entry
            return entry

        monkeypatch.setattr(app.sync, "find_entry", find_entry)
        return state

    return setup


def _op(operation_id, base_revision, score=7, note="Synthetic offline note"):
    return MoodUpsert(operation_id=operation_id, base_revision=base_revision, score=score,
                      note=note, created_at=RECORDED_AT)


def test_two_updates_from_the_same_revision_cannot_both_apply(
    client, auth_headers, db, created, user_id, interleave
):
    client_id, _ = created
    race = interleave(
        lambda other: app.sync.apply_operation(other, user_id, client_id, _op(new_id(), 1, score=10))
    )
    response = sync_put(client, auth_headers, client_id, new_id(), 1, score=2)

    assert race["lookups"] == 2  # the request rolled back and started again from step 3
    assert response.status_code == 409  # not a lost update
    assert response.json()["detail"]["server_entry"]["score"] == 10
    assert counts(db) == (1, 2)


def test_a_resend_racing_its_first_attempt_gets_the_stored_acknowledgement(
    client, auth_headers, db, created, user_id, interleave
):
    client_id, _ = created
    operation_id = new_id()
    stored = {}

    def first_attempt(other):
        stored["outcome"] = app.sync.apply_operation(other, user_id, client_id, _op(operation_id, 1, score=9))

    race = interleave(first_attempt)
    response = sync_put(client, auth_headers, client_id, operation_id, 1, score=9)

    assert race["lookups"] == 1  # the restart found the stored acknowledgement in step 3
    assert response.status_code == 200
    assert response.text == stored["outcome"].body
    assert response.json()["revision"] == 2  # applied once
    assert counts(db) == (1, 2)


def test_two_creates_of_the_same_client_id_give_one_entry(client, auth_headers, db, user_id, interleave):
    client_id = new_id()
    race = interleave(
        lambda other: app.sync.apply_operation(other, user_id, client_id, _op(new_id(), None, score=3)),
        stale="none",
    )
    response = sync_put(client, auth_headers, client_id, new_id(), None, score=8)

    assert race["lookups"] == 2
    assert response.status_code == 409
    assert response.json()["detail"]["server_entry"]["score"] == 3
    assert counts(db) == (1, 1)


def test_a_create_resend_racing_its_first_attempt_gets_the_stored_acknowledgement(
    client, auth_headers, db, user_id, interleave
):
    client_id, operation_id = new_id(), new_id()
    stored = {}

    def first_attempt(other):
        stored["outcome"] = app.sync.apply_operation(other, user_id, client_id, _op(operation_id, None))

    race = interleave(first_attempt, stale="none")
    response = sync_put(client, auth_headers, client_id, operation_id, None)

    assert race["lookups"] == 1
    assert response.status_code == 201
    assert response.text == stored["outcome"].body
    assert counts(db) == (1, 1)


def test_retries_are_bounded_and_leave_nothing_half_written(
    client, auth_headers, db, created, monkeypatch
):
    client_id, _ = created
    # The lookup always misses the existing entry, so every INSERT collides.
    monkeypatch.setattr(app.sync, "find_entry", lambda db, user_id, client_id: None)
    with pytest.raises(IntegrityError):
        sync_put(client, auth_headers, client_id, new_id(), None)
    assert counts(db) == (1, 1)
