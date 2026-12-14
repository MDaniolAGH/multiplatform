"""Mood entry CRUD, validation, pagination, ownership and statistics."""

import pytest


def _create(client, headers, score=7, note="Synthetic note"):
    response = client.post("/moods", json={"score": score, "note": note}, headers=headers)
    assert response.status_code == 201, response.text
    return response.json()


# ---------------------------------------------------------------------------
# Authentication is required everywhere
# ---------------------------------------------------------------------------

@pytest.mark.parametrize(
    "method, path",
    [
        ("GET", "/moods"),
        ("POST", "/moods"),
        ("GET", "/moods/stats/summary"),
        ("GET", "/moods/1"),
        ("PUT", "/moods/1"),
        ("DELETE", "/moods/1"),
    ],
)
def test_moods_require_a_token(client, method, path):
    response = client.request(method, path, json={"score": 5})
    assert response.status_code == 401
    assert response.json() == {"detail": "Not authenticated"}


# ---------------------------------------------------------------------------
# POST /moods
# ---------------------------------------------------------------------------

def test_create_returns_201_with_all_fields(client, auth_headers):
    response = client.post("/moods", json={"score": 8, "note": "Good lab session"}, headers=auth_headers)
    assert response.status_code == 201
    body = response.json()
    # client_id and revision were added for offline sync (Lecture 7).
    assert set(body) == {"id", "client_id", "revision", "score", "note", "created_at"}
    assert isinstance(body["id"], int)
    assert body["score"] == 8
    assert body["note"] == "Good lab session"
    assert body["created_at"].endswith("Z")


def test_create_without_note(client, auth_headers):
    response = client.post("/moods", json={"score": 5}, headers=auth_headers)
    assert response.status_code == 201
    assert response.json()["note"] is None


@pytest.mark.parametrize("score", [1, 10])
def test_score_bounds_are_inclusive(client, auth_headers, score):
    assert client.post("/moods", json={"score": score}, headers=auth_headers).status_code == 201


@pytest.mark.parametrize(
    "body, field",
    [
        ({"score": 0}, "score"),
        ({"score": 11}, "score"),
        ({"score": -3}, "score"),
        ({"score": 5.5}, "score"),
        ({"score": "abc"}, "score"),
        ({}, "score"),
        ({"score": 5, "note": "x" * 2001}, "note"),
    ],
    ids=["zero", "eleven", "negative", "fraction", "text", "missing", "note-2001"],
)
def test_create_validation_errors(client, auth_headers, body, field):
    response = client.post("/moods", json=body, headers=auth_headers)
    assert response.status_code == 422
    detail = response.json()["detail"]
    assert isinstance(detail, list)
    assert {"type", "loc", "msg"} <= set(detail[0])
    assert detail[0]["loc"][:2] == ["body", field]


def test_note_of_2000_characters_is_accepted(client, auth_headers):
    response = client.post("/moods", json={"score": 5, "note": "ą" * 2000}, headers=auth_headers)
    assert response.status_code == 201
    assert len(response.json()["note"]) == 2000


def test_note_with_unpaired_surrogate_is_422(client, auth_headers):
    response = client.post(
        "/moods",
        content=b'{"score": 5, "note": "bad \\udc00 text"}',
        headers={**auth_headers, "Content-Type": "application/json"},
    )
    assert response.status_code == 422
    assert response.json()["detail"][0]["type"] == "string_unicode"


# ---------------------------------------------------------------------------
# GET /moods
# ---------------------------------------------------------------------------

def test_list_shape_and_newest_first(client, auth_headers):
    created = [_create(client, auth_headers, score=s, note=f"entry {s}") for s in (3, 5, 9)]
    response = client.get("/moods", headers=auth_headers)
    assert response.status_code == 200
    body = response.json()
    assert set(body) == {"entries", "total"}
    assert body["total"] == 3
    assert [e["id"] for e in body["entries"]] == [e["id"] for e in reversed(created)]
    assert body["entries"][0] == created[-1]


def test_list_is_empty_for_a_new_user(client, auth_headers):
    assert client.get("/moods", headers=auth_headers).json() == {"entries": [], "total": 0}


def test_skip_and_limit(client, auth_headers):
    ids = [_create(client, auth_headers, score=s)["id"] for s in range(1, 6)]
    newest_first = list(reversed(ids))

    page = client.get("/moods", params={"limit": 2}, headers=auth_headers).json()
    assert page["total"] == 5
    assert [e["id"] for e in page["entries"]] == newest_first[:2]

    page = client.get("/moods", params={"skip": 2, "limit": 2}, headers=auth_headers).json()
    assert [e["id"] for e in page["entries"]] == newest_first[2:4]

    page = client.get("/moods", params={"skip": 4}, headers=auth_headers).json()
    assert [e["id"] for e in page["entries"]] == newest_first[4:]
    assert page["total"] == 5

    page = client.get("/moods", params={"skip": 10}, headers=auth_headers).json()
    assert page == {"entries": [], "total": 5}


@pytest.mark.parametrize("params", [{"limit": 0}, {"limit": 201}, {"skip": -1}, {"limit": "many"}])
def test_invalid_pagination_is_422(client, auth_headers, params):
    response = client.get("/moods", params=params, headers=auth_headers)
    assert response.status_code == 422
    assert response.json()["detail"][0]["loc"][0] == "query"


# ---------------------------------------------------------------------------
# GET / PUT / DELETE /moods/{id}
# ---------------------------------------------------------------------------

def test_get_by_id(client, auth_headers):
    entry = _create(client, auth_headers)
    response = client.get(f"/moods/{entry['id']}", headers=auth_headers)
    assert response.status_code == 200
    assert response.json() == entry


def test_put_replaces_score_and_note_but_not_created_at(client, auth_headers):
    entry = _create(client, auth_headers, score=4, note="Before")
    response = client.put(
        f"/moods/{entry['id']}", json={"score": 9, "note": "After"}, headers=auth_headers
    )
    assert response.status_code == 200
    updated = response.json()
    assert updated == {**entry, "score": 9, "note": "After", "revision": entry["revision"] + 1}
    assert client.get(f"/moods/{entry['id']}", headers=auth_headers).json() == updated


def test_put_without_note_clears_it(client, auth_headers):
    entry = _create(client, auth_headers, note="Will be removed")
    response = client.put(f"/moods/{entry['id']}", json={"score": 6}, headers=auth_headers)
    assert response.status_code == 200
    assert response.json()["note"] is None


def test_put_validates_like_post(client, auth_headers):
    entry = _create(client, auth_headers)
    response = client.put(f"/moods/{entry['id']}", json={"score": 0}, headers=auth_headers)
    assert response.status_code == 422


def test_delete(client, auth_headers):
    entry = _create(client, auth_headers)
    response = client.delete(f"/moods/{entry['id']}", headers=auth_headers)
    assert response.status_code == 204
    assert response.content == b""
    assert client.get(f"/moods/{entry['id']}", headers=auth_headers).status_code == 404
    assert client.get("/moods", headers=auth_headers).json()["total"] == 0


@pytest.mark.parametrize("method", ["GET", "PUT", "DELETE"])
def test_missing_id_is_404(client, auth_headers, method):
    response = client.request(method, "/moods/999999", json={"score": 5}, headers=auth_headers)
    assert response.status_code == 404
    assert response.json() == {"detail": "Mood entry not found"}


@pytest.mark.parametrize("method", ["GET", "PUT", "DELETE"])
def test_another_users_entry_is_404(client, auth_headers, other_headers, method):
    entry = _create(client, auth_headers, score=3, note="Ala's private note")
    response = client.request(method, f"/moods/{entry['id']}", json={"score": 10}, headers=other_headers)
    assert response.status_code == 404
    assert response.json() == {"detail": "Mood entry not found"}
    # The owner's entry is unchanged.
    assert client.get(f"/moods/{entry['id']}", headers=auth_headers).json() == entry


def test_list_shows_only_own_entries(client, auth_headers, other_headers):
    _create(client, auth_headers)
    _create(client, auth_headers)
    own = _create(client, other_headers)
    assert client.get("/moods", headers=other_headers).json() == {"entries": [own], "total": 1}


@pytest.mark.parametrize("method", ["GET", "PUT", "DELETE"])
def test_non_numeric_id_is_422(client, auth_headers, method):
    response = client.request(method, "/moods/abc", json={"score": 5}, headers=auth_headers)
    assert response.status_code == 422
    assert response.json()["detail"][0]["loc"] == ["path", "mood_id"]


# ---------------------------------------------------------------------------
# GET /moods/stats/summary
# ---------------------------------------------------------------------------

def test_stats_with_no_entries(client, auth_headers):
    response = client.get("/moods/stats/summary", headers=auth_headers)
    assert response.status_code == 200
    assert response.json() == {
        "total_entries": 0,
        "average_score": None,
        "min_score": None,
        "max_score": None,
        "date_from": None,
        "date_to": None,
    }


def test_stats_summary(client, auth_headers, other_headers):
    first = _create(client, auth_headers, score=1)
    _create(client, auth_headers, score=2)
    last = _create(client, auth_headers, score=2)
    _create(client, other_headers, score=10)  # another user's entry is not counted

    response = client.get("/moods/stats/summary", headers=auth_headers)
    assert response.status_code == 200
    assert response.json() == {
        "total_entries": 3,
        "average_score": 1.67,
        "min_score": 1,
        "max_score": 2,
        "date_from": first["created_at"],
        "date_to": last["created_at"],
    }
