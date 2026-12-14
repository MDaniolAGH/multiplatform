"""
L06 compatibility regression.

Lecture 6 clients use the request and response examples in README.md
("API Contract" and "Example curl Commands"). They must keep working
against the extended backend: the only change allowed is two ADDED
fields in every entry response, `client_id` and `revision`.
"""

import uuid
from datetime import datetime, timedelta, timezone

L06_MOOD_KEYS = {"id", "score", "note", "created_at"}
ADDED_IN_L07 = {"client_id", "revision"}


def assert_l06_mood(body, score, note):
    """The L06 fields with their L06 types and values; nothing removed or renamed."""
    assert set(body) == L06_MOOD_KEYS | ADDED_IN_L07
    assert type(body["id"]) is int
    assert body["score"] == score
    assert body["note"] == note
    assert body["created_at"].endswith("Z")
    assert datetime.fromisoformat(body["created_at"]).utcoffset() == timedelta(0)
    # The additions: a server-generated UUID and a revision counter.
    assert str(uuid.UUID(body["client_id"])) == body["client_id"]
    assert type(body["revision"]) is int


def test_the_l06_examples_still_work(client):
    # Health check
    assert client.get("/").json() == {"status": "ok", "message": "Mood Tracker API is running"}

    # Register (JSON): 201 with the user, no token
    response = client.post(
        "/auth/register",
        json={"email": "student@example.com", "username": "student1", "password": "secret123"},
    )
    assert response.status_code == 201
    user = response.json()
    assert set(user) == {"id", "email", "username", "created_at"}

    # Log in (form data, not JSON; "username" holds the email)
    response = client.post("/auth/login", data={"username": "student@example.com", "password": "secret123"})
    assert response.status_code == 200
    token = response.json()
    assert set(token) == {"access_token", "refresh_token", "token_type"}
    assert token["token_type"] == "bearer"
    headers = {"Authorization": f"Bearer {token['access_token']}"}

    assert client.get("/auth/me", headers=headers).json() == user

    # Create an entry
    response = client.post("/moods", json={"score": 8, "note": "Had a good day in the lab"}, headers=headers)
    assert response.status_code == 201
    created = response.json()
    assert_l06_mood(created, 8, "Had a good day in the lab")
    assert created["revision"] == 1
    second = client.post("/moods", json={"score": 4, "note": None}, headers=headers).json()
    assert_l06_mood(second, 4, None)
    assert second["client_id"] != created["client_id"]

    # List: {"entries": [...], "total": n}, newest first
    listing = client.get("/moods", headers=headers).json()
    assert set(listing) == {"entries", "total"}
    assert listing["total"] == 2
    assert [e["id"] for e in listing["entries"]] == [second["id"], created["id"]]
    for entry in listing["entries"]:
        assert set(entry) == L06_MOOD_KEYS | ADDED_IN_L07
    page = client.get("/moods", params={"skip": 0, "limit": 1}, headers=headers).json()
    assert (len(page["entries"]), page["total"]) == (1, 2)
    today = datetime.now(timezone.utc).date().isoformat()
    day = client.get("/moods", params={"date_from": today, "date_to": today}, headers=headers).json()
    assert day["total"] == 2

    # One entry, replace it, delete it
    assert client.get(f"/moods/{created['id']}", headers=headers).json() == created
    response = client.put(
        f"/moods/{created['id']}", json={"score": 9, "note": "Even better than I thought"}, headers=headers
    )
    assert response.status_code == 200
    replaced = response.json()
    assert_l06_mood(replaced, 9, "Even better than I thought")
    assert (replaced["id"], replaced["created_at"]) == (created["id"], created["created_at"])
    response = client.delete(f"/moods/{created['id']}", headers=headers)
    assert (response.status_code, response.content) == (204, b"")

    # Statistics
    stats = client.get("/moods/stats/summary", headers=headers).json()
    assert stats == {
        "total_entries": 1, "average_score": 4.0, "min_score": 4, "max_score": 4,
        "date_from": second["created_at"], "date_to": second["created_at"],
    }

    # Documented errors keep their shapes
    response = client.get(f"/moods/{created['id']}", headers=headers)
    assert (response.status_code, response.json()) == (404, {"detail": "Mood entry not found"})
    response = client.get("/moods/abc", headers=headers)
    assert response.status_code == 422
    assert response.json()["detail"][0]["type"] == "int_parsing"
    response = client.post("/moods", json={"score": 11}, headers=headers)
    assert response.status_code == 422
    assert response.json()["detail"][0]["loc"] == ["body", "score"]
    response = client.get("/moods")
    assert (response.status_code, response.json()) == (401, {"detail": "Not authenticated"})
    response = client.get("/moods", headers={"Authorization": "Bearer expired-or-bad"})
    assert (response.status_code, response.json()) == (401, {"detail": "Could not validate credentials"})
    response = client.post("/auth/login", data={"username": "student@example.com", "password": "wrong-one"})
    assert (response.status_code, response.json()) == (401, {"detail": "Incorrect email or password"})


def test_l06_routes_and_the_sync_route_share_the_entries(client, auth_headers):
    """An entry created through POST /moods can be updated through the sync route, and back."""
    entry = client.post("/moods", json={"score": 5, "note": "From an L06 client"}, headers=auth_headers).json()
    body = {"operation_id": str(uuid.uuid4()), "base_revision": entry["revision"], "score": 6, "note": "Synced"}
    response = client.put(f"/moods/by-client-id/{entry['client_id']}", json=body, headers=auth_headers)
    assert response.status_code == 200
    assert (response.json()["id"], response.json()["revision"]) == (entry["id"], 2)

    replaced = client.put(f"/moods/{entry['id']}", json={"score": 7}, headers=auth_headers).json()
    assert replaced["revision"] == 3
