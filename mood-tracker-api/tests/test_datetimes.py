"""UTC storage, 'Z' serialisation and date filters with offsets."""

from datetime import datetime, timedelta, timezone

import pytest
from sqlalchemy import text
from sqlalchemy.exc import StatementError

from app.models import MoodEntry, User

CET = timezone(timedelta(hours=1))


def _ala(db):
    return db.query(User).filter(User.email == "ala@example.com").one()


def _insert(db, user, when, score=5):
    entry = MoodEntry(user_id=user.id, score=score, note=None, created_at=when)
    db.add(entry)
    db.commit()
    return entry.id


# ---------------------------------------------------------------------------
# Serialisation
# ---------------------------------------------------------------------------

def test_created_at_ends_with_z_and_round_trips(client, auth_headers):
    before = datetime.now(timezone.utc)
    created = client.post("/moods", json={"score": 6}, headers=auth_headers).json()
    after = datetime.now(timezone.utc)

    stamp = created["created_at"]
    assert stamp.endswith("Z")
    parsed = datetime.fromisoformat(stamp)
    assert parsed.utcoffset() == timedelta(0)
    assert before - timedelta(seconds=1) <= parsed <= after + timedelta(seconds=1)

    # The same string comes back from every endpoint.
    assert client.get(f"/moods/{created['id']}", headers=auth_headers).json()["created_at"] == stamp
    assert client.get("/moods", headers=auth_headers).json()["entries"][0]["created_at"] == stamp
    stats = client.get("/moods/stats/summary", headers=auth_headers).json()
    assert stats["date_from"] == stats["date_to"] == stamp


# ---------------------------------------------------------------------------
# Storage (models.UTCDateTime)
# ---------------------------------------------------------------------------

def test_offset_is_converted_to_utc_when_stored(client, auth_headers, db):
    entry_id = _insert(db, _ala(db), datetime(2026, 3, 11, 1, 30, tzinfo=CET))

    stored = db.execute(text("SELECT created_at FROM mood_entries WHERE id = :id"), {"id": entry_id}).scalar_one()
    assert stored.startswith("2026-03-11 00:30:00")  # UTC wall time, no offset

    response = client.get(f"/moods/{entry_id}", headers=auth_headers)
    assert response.json()["created_at"] == "2026-03-11T00:30:00Z"


def test_naive_datetime_is_refused_by_the_column(auth_headers, db):
    with pytest.raises(StatementError, match="Naive datetime"):
        _insert(db, _ala(db), datetime(2026, 3, 11, 0, 30))
    db.rollback()


# ---------------------------------------------------------------------------
# date_from / date_to
# ---------------------------------------------------------------------------

@pytest.fixture
def spread(client, auth_headers, db):
    """Four entries around midnight UTC between 10 and 12 March 2026."""
    user = _ala(db)
    moments = {
        "A": datetime(2026, 3, 10, 23, 30, tzinfo=timezone.utc),
        "B": datetime(2026, 3, 11, 0, 30, tzinfo=timezone.utc),
        "C": datetime(2026, 3, 11, 23, 59, 59, tzinfo=timezone.utc),
        "D": datetime(2026, 3, 12, 0, 0, tzinfo=timezone.utc),
    }
    return {_insert(db, user, when): name for name, when in moments.items()}


def _names(client, headers, spread, **params):
    response = client.get("/moods", params=params, headers=headers)
    assert response.status_code == 200, response.text
    body = response.json()
    names = sorted(spread[e["id"]] for e in body["entries"])
    assert body["total"] == len(names)
    return "".join(names)


@pytest.mark.parametrize(
    "params, expected",
    [
        ({}, "ABCD"),
        # A plain date is a whole day in UTC.
        ({"date_from": "2026-03-11"}, "BCD"),
        ({"date_to": "2026-03-11"}, "ABC"),
        ({"date_from": "2026-03-11", "date_to": "2026-03-11"}, "BC"),
        # Date-times with an offset are converted to UTC before comparing.
        ({"date_from": "2026-03-11T00:00:00+01:00"}, "ABCD"),  # = 10 March 23:00 UTC
        ({"date_to": "2026-03-11T01:00:00+01:00"}, "A"),        # = 11 March 00:00 UTC
        ({"date_from": "2026-03-11T01:30:00+01:00", "date_to": "2026-03-11T00:30:00Z"}, "B"),
        # Both bounds are inclusive.
        ({"date_from": "2026-03-11T00:30:00Z"}, "BCD"),
        ({"date_to": "2026-03-11T00:30:00Z"}, "AB"),
        ({"date_to": "2026-03-10T18:30:00-05:00"}, "A"),         # = 10 March 23:30 UTC
    ],
)
def test_date_filters(client, auth_headers, spread, params, expected):
    assert _names(client, auth_headers, spread, **params) == expected


def test_newest_first_by_created_at(client, auth_headers, spread):
    entries = client.get("/moods", headers=auth_headers).json()["entries"]
    assert [spread[e["id"]] for e in entries] == ["D", "C", "B", "A"]
    assert [e["created_at"] for e in entries] == [
        "2026-03-12T00:00:00Z",
        "2026-03-11T23:59:59Z",
        "2026-03-11T00:30:00Z",
        "2026-03-10T23:30:00Z",
    ]


@pytest.mark.parametrize(
    "value",
    [
        "2026-03-11T00:00:00",   # no offset: ambiguous
        "2026-02-30",            # not a real day
        "yesterday",
    ],
)
def test_invalid_date_filter_is_422(client, auth_headers, value):
    response = client.get("/moods", params={"date_from": value}, headers=auth_headers)
    assert response.status_code == 422
    (error,) = response.json()["detail"]
    assert error["loc"] == ["query", "date_from"]
    assert error["type"] == "invalid_time_bound"


def test_unencoded_plus_in_url_is_422(client, auth_headers):
    # In a query string '+' means a space, so the offset is lost; send %2B.
    bad = client.get("/moods?date_from=2026-03-11T00:00:00+01:00", headers=auth_headers)
    assert bad.status_code == 422
    good = client.get("/moods?date_from=2026-03-11T00:00:00%2B01:00", headers=auth_headers)
    assert good.status_code == 200
