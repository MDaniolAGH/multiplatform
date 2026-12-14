# Mood Tracker API

REST API backend for the **Mood Tracker** mobile application, built as a reference implementation for the *Multiplatform Mobile Software Engineering in Practice* course at AGH University of Krakow.

## Tech Stack

- **FastAPI**: Python web framework with automatic OpenAPI docs
- **SQLAlchemy**: ORM for database access
- **SQLite**: file-based database (no setup required)
- **JWT** (PyJWT): stateless authentication with access and refresh tokens
- **bcrypt**: password hashing

## Project Structure

```
mood-tracker-api/
├── requirements.txt        # Runtime dependencies (exact versions)
├── requirements-dev.txt    # Test dependencies
├── pytest.ini              # Test settings
├── README.md               # This file
├── app/
│   ├── main.py             # FastAPI application, CORS, error handling
│   ├── config.py           # Settings from environment variables
│   ├── database.py         # SQLAlchemy engine & session setup
│   ├── models.py           # ORM models (User, MoodEntry, AppliedOperation), UTC date-time column, schema check
│   ├── schemas.py          # Pydantic request/response schemas
│   ├── auth.py             # Password hashing, JWT, auth dependency
│   ├── sync.py             # Replay-safe upsert for offline sync (processing order)
│   ├── seed.py             # Creates a synthetic demo account for classes
│   └── routers/
│       ├── auth_router.py  # /auth/* endpoints
│       └── mood_router.py  # /moods/* endpoints
└── tests/                  # pytest suite (uses a temporary database)
```

## Requirements

- **Python 3.11 or newer** (tested on 3.11 and 3.12). The pinned releases of FastAPI, Starlette, Uvicorn and SQLAlchemy do not install on Python 3.10. Check with `python3 --version`.
- Nothing else: SQLite is part of Python.

## Setup

All commands run in the `mood-tracker-api` directory.

### 1. Create a virtual environment

```bash
cd mood-tracker-api
python3 -m venv venv
source venv/bin/activate      # macOS / Linux
# venv\Scripts\activate       # Windows
```

### 2. Install dependencies

```bash
pip install -r requirements.txt
```

### 3. Run the server

```bash
uvicorn app.main:app --reload
```

The API is available at **http://localhost:8000** (the same as http://127.0.0.1:8000). Interactive documentation, generated from the code:

- Swagger UI: http://localhost:8000/docs
- ReDoc: http://localhost:8000/redoc

On startup the server creates `mood_tracker.db` in the current directory if it does not exist, and prints a warning while `SECRET_KEY` is the development default. If the file was created by an older version of the server, it stops and prints how to reset it (see [Database schema changes](#database-schema-changes)).

### 4. Create a demo account (optional)

For classes, create one synthetic account with eight synthetic mood entries (invented notes, spread over the last nine days). Each entry gets a new random `client_id` and revision 1, as if created with `POST /moods`. The password is never stored in the code: pass it in an environment variable, as an argument, or type it when asked.

```bash
# macOS / Linux
SEED_PASSWORD='choose-a-password' python -m app.seed --email demo@example.com

# Windows (PowerShell)
$env:SEED_PASSWORD = "choose-a-password"
python -m app.seed --email demo@example.com
```

| Option | Environment variable | Meaning |
|---|---|---|
| `--email` | `SEED_EMAIL` | Account email (required) |
| `--password` | `SEED_PASSWORD` | Account password (required; prompted for if missing in a terminal) |
| `--username` | `SEED_USERNAME` | Display name; default: the part of the email before `@` |
| `--reset` | | Set the password again and replace the account's entries with the synthetic ones; also deletes the account's stored sync acknowledgements |

Running the command again is safe: an existing account keeps its password and entries, and the synthetic entries are added only to an account with no entries. Use `--reset` to return the account to its initial state. Run it from the same directory as the server, so that both use the same database file.

### 5. Run the tests

```bash
pip install -r requirements-dev.txt
pytest
```

The tests use a temporary database and never touch `mood_tracker.db`.

## Environment Variables

| Variable | Default | Description |
|---|---|---|
| `SECRET_KEY` | `dev-secret-key-change-me-in-production` | Key that signs the JWTs. The default is public: anyone could forge tokens for a server that uses it. **Every deployment other than your own machine must set its own key**, e.g. `python -c "import secrets; print(secrets.token_hex(32))"`. Changing it invalidates all issued tokens. |
| `ACCESS_TOKEN_EXPIRE_MINUTES` | `30` | Access token lifetime in minutes |
| `REFRESH_TOKEN_EXPIRE_DAYS` | `7` | Refresh token lifetime in days |
| `DATABASE_URL` | `sqlite:///./mood_tracker.db` | SQLAlchemy database URL |
| `CORS_ORIGINS` | (empty) | Extra browser origins to allow, comma-separated, e.g. a deployed web build (see [CORS](#cors-browsers-only)) |

Classroom values for the token lifetime:

```bash
# A whole lecture and laboratory without logging in again (4 hours):
ACCESS_TOKEN_EXPIRE_MINUTES=240 uvicorn app.main:app --reload

# Demonstrating expiry and refresh (2 minutes):
ACCESS_TOKEN_EXPIRE_MINUTES=2 uvicorn app.main:app --reload
```

On Windows PowerShell, set the variable first: `$env:ACCESS_TOKEN_EXPIRE_MINUTES = "2"`.

## API Contract

### Endpoints

"Auth" means the request needs the header `Authorization: Bearer <access_token>`.

| Method | Path | Auth | Request | Success response |
|---|---|---|---|---|
| GET | `/` | No | | 200 `{"status": "ok", "message": "Mood Tracker API is running"}` |
| POST | `/auth/register` | No | JSON `{"email", "username", "password"}` | 201 **User** |
| POST | `/auth/login` | No | **Form** (`application/x-www-form-urlencoded`): `username=<email>&password=<password>` | 200 **Token** |
| POST | `/auth/refresh` | No | JSON `{"refresh_token": "<refresh token>"}` | 200 **Token** |
| GET | `/auth/me` | Yes | | 200 **User** |
| POST | `/moods` | Yes | JSON `{"score", "note"}` | 201 **Mood** |
| GET | `/moods` | Yes | Query: `date_from`, `date_to`, `skip`, `limit` (all optional) | 200 `{"entries": [Mood, ...], "total": n}` |
| GET | `/moods/stats/summary` | Yes | | 200 **Stats** |
| GET | `/moods/{id}` | Yes | | 200 **Mood** |
| PUT | `/moods/{id}` | Yes | JSON `{"score", "note"}` (replaces both) | 200 **Mood** |
| DELETE | `/moods/{id}` | Yes | | 204, empty body |
| PUT | `/moods/by-client-id/{client_id}` | Yes | JSON `{"operation_id", "base_revision", "score", "note", "created_at"}` | 201 (created) or 200 (updated) **Acknowledgement**; see [Offline sync](#offline-sync-lecture-7) |

Request rules:

- **email**: a valid address, unique. **username**: 3 to 100 characters, unique.
- **password**: at least 6 characters and **at most 72 bytes in UTF-8**, the limit of bcrypt. ASCII characters take 1 byte, Polish letters such as `ą` take 2, emoji take 4. A longer password is rejected with 422 (error type `password_too_long`); it is never silently shortened.
- **score**: integer from 1 to 10. **note**: optional string of at most 2000 characters, or `null`.
- **PUT /moods/{id}** replaces the entry: `score` is required, and an omitted `note` becomes `null`. `created_at` never changes.
- **skip**: at least 0 (default 0). **limit**: 1 to 200 (default 50). `total` counts all entries matching the date filters, before `skip` and `limit`.
- **date_from** / **date_to** (inclusive): see [Dates and times](#dates-and-times-utc).
- Entry IDs are integers assigned by the server. `POST /moods` also gives the entry a random UUID `client_id` and `revision` 1, and sets `created_at` to the moment it is stored; `PUT /moods/{id}` adds 1 to `revision`. Through the sync route the client chooses `client_id` and `created_at` (see [Offline sync](#offline-sync-lecture-7)).

Response bodies:

```jsonc
// User
{"id": 1, "email": "student@example.com", "username": "student1", "created_at": "2026-12-07T23:29:24.415503Z"}

// Token
{"access_token": "eyJ...", "refresh_token": "eyJ...", "token_type": "bearer"}

// Mood. client_id and revision were added for offline sync (Lecture 7); a client
// that does not use them can ignore them.
{"id": 7, "client_id": "0e7a1d2c-8b1f-4c1e-9f00-5d6b3a2e4f10", "revision": 1,
 "score": 8, "note": "Had a good day in the lab", "created_at": "2026-12-07T23:29:24.415503Z"}

// Stats: averages are rounded to 2 decimal places; date_from / date_to are the
// created_at of the oldest and newest entry. With no entries: 0 and nulls.
{"total_entries": 3, "average_score": 6.67, "min_score": 4, "max_score": 9,
 "date_from": "2026-12-01T08:15:00Z", "date_to": "2026-12-07T23:29:24.415503Z"}
```

Entries are listed newest first (by `created_at`).

### Errors

Errors raised by the routes have a string `detail`, except the 409 of the sync route, whose `detail` is an object:

| Status | `detail` | When |
|---|---|---|
| 400 | `Email already registered` / `Username already taken` | Registration with an existing email or username (`Email or username already registered` if two such registrations arrive at the same moment) |
| 401 | `Not authenticated` | No `Authorization: Bearer ...` header |
| 401 | `Could not validate credentials` | The token is malformed, has a bad signature, has expired, is the wrong type (a refresh token sent as an access token, or the reverse), or its user no longer exists. Also from `/auth/refresh` for a bad refresh token. |
| 401 | `Incorrect email or password` | Login only |
| 404 | `Mood entry not found` | The ID does not exist **or belongs to another user** (the API does not reveal which). From the sync route: `base_revision` is not `null`, but this user has no entry with that `client_id`. |
| 409 | `{"code": "revision_conflict", "server_entry": {...}}` (an object) | Sync route only: `base_revision` is not the entry's current revision, or a create (`base_revision` `null`) names an entry that exists. See [Offline sync](#offline-sync-lecture-7). |

Every 401 response carries the header `WWW-Authenticate: Bearer`. A client should react to 401 on a protected request by refreshing once and, if that fails, signing the user out. The refresh step arrives in Lecture 10; until then (Lecture 6) the app simply asks the user to log in again.

Validation errors (422) come from FastAPI and have a **list** in `detail`, one item per problem:

```json
{
  "detail": [
    {
      "type": "less_than_equal",
      "loc": ["body", "score"],
      "msg": "Input should be less than or equal to 10",
      "input": 11,
      "ctx": {"le": 10}
    }
  ]
}
```

`loc` starts with where the problem is: `body`, `query` or `path` (for example `["path", "mood_id"]` for `/moods/abc`). A missing body gives `"loc": ["body"]`. Each item repeats the rejected `input`, including a rejected password, so a client should not log these responses.

### Tokens

- Access and refresh tokens are JWTs signed with HS256 and `SECRET_KEY`. Their claims are `sub` (user ID), `type` (`access` or `refresh`), `iat`, `exp` and `jti` (a random ID). The payload is readable by anyone who has the token; only the signature protects it from changes.
- `/auth/refresh` returns a new pair. The server keeps no record of issued tokens, so an older refresh token remains valid until it expires, and "logging out" means the client deletes its tokens.

### Dates and times (UTC)

- Every date-time in a response is **UTC, in ISO 8601 with a `Z` suffix**, for example `2026-12-07T23:29:24.415503Z` (fractional seconds are omitted when they are zero, e.g. `2026-12-07T13:38:00Z`). In Dart, `DateTime.parse` returns a UTC `DateTime`; call `.toLocal()` only for display.
- The database stores UTC. SQLite has no date-time type with an offset, and SQLAlchemy's plain `DateTime` silently drops offsets, so `models.UTCDateTime` converts every value to UTC on the way in and marks it as UTC on the way out.
- `date_from` and `date_to` accept either:
  - `YYYY-MM-DD`: a whole calendar day **in UTC** (`date_from` from 00:00, `date_to` up to the end of that day), or
  - an ISO 8601 date-time **with an offset**, e.g. `2026-12-07T10:00:00Z` or `2026-12-07T11:00:00+01:00`, converted to UTC before comparing.

  A date-time without an offset (e.g. `2026-12-07T10:00:00`, which is what Dart's `toIso8601String()` gives for a local `DateTime`) is rejected with 422 (`invalid_time_bound`). Send `dateTime.toUtc().toIso8601String()`. In a URL, `+` means a space, so write `+01:00` as `%2B01:00`; building the URL with Dart's `Uri(queryParameters: ...)` does this for you.
- `created_at` in the body of the sync route follows the same rule: it needs `Z` or an offset and is converted to UTC before it is stored. Without one it is rejected with 422 (`datetime_without_offset`).

### Offline sync (Lecture 7)

`PUT /moods/by-client-id/{client_id}` lets an app that records entries offline send them later without losing edits or creating duplicates. It is an idempotent create-or-update keyed by a UUID that the app chooses for the entry, `client_id`, so an edit queued before the entry's create was acknowledged already knows its target.

Each request carries one **operation** with its own UUID, `operation_id`. Sending the same operation again (for example after a timeout, when the app cannot know whether the server applied it) returns the first answer again and changes nothing. A new edit is a new operation with a new `operation_id`.

Request body:

```json
{
  "operation_id": "6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b",
  "base_revision": null,
  "score": 7,
  "note": "Recorded on the train, offline",
  "created_at": "2026-12-10T07:45:00Z"
}
```

- **client_id** (in the path) and **operation_id**: UUIDs. The same UUID in upper or lower case is the same UUID; responses use lower case with hyphens.
- **base_revision**: required; `null` to create the entry, otherwise the revision this device last had acknowledged for it (an integer, at least 1). Read it when the operation is sent, not when it is queued.
- **score**, **note**: as for `POST /moods`; an omitted `note` becomes `null`.
- **created_at**: when the user recorded the entry, an ISO 8601 date-time with `Z` or an offset; stored in UTC. Required to create, ignored on updates (it never changes). A date-time without an offset, a plain date or a number is rejected with 422 (`datetime_without_offset`).

Processing order:

1. Authenticate: a missing or invalid token gives 401, even if the body is invalid too. (Only a body that is not JSON at all gets 422 first, because FastAPI reads it before the token.)
2. Validate the path and the body: 422.
3. If this user has already sent this `operation_id`, return the stored acknowledgement (the same status code and body) and change nothing.
4. Look up the entry by the signed-in user and `client_id`.
5. No entry: `base_revision` `null` creates it with revision 1, **201**; any other `base_revision` gives **404** `{"detail": "Mood entry not found"}`.
6. The entry exists and `base_revision` equals its revision: apply `score` and `note`, add 1 to the revision, **200**.
7. Otherwise **409**, and nothing is applied.

The acknowledgement of every applied operation (steps 5 and 6) is stored in the same database transaction as the change: either both are saved or neither is. A 404 or a 409 is not an applied operation and is not stored, so the same operation sent again is evaluated again; the app resolves a conflict with a new `operation_id`. If two requests race, the unique constraints and the revision condition in the `UPDATE` let only one of them win, and the other starts again from step 3. The code is in `app/sync.py`.

Acknowledgement (201 created, 200 updated):

```json
{"id": 12, "client_id": "0e7a1d2c-8b1f-4c1e-9f00-5d6b3a2e4f10", "revision": 1,
 "operation_id": "6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b",
 "score": 7, "note": "Recorded on the train, offline", "created_at": "2026-12-10T07:45:00Z"}
```

Conflict (409). `server_entry` is the server's current entry, as in a 200 response, for the user to review. Its `operation_id` is the operation that produced that revision, or `null` if `POST /moods`, `PUT /moods/{id}` or the seed command did.

```json
{"detail": {"code": "revision_conflict",
            "server_entry": {"id": 12, "client_id": "0e7a1d2c-8b1f-4c1e-9f00-5d6b3a2e4f10", "revision": 2,
                             "operation_id": "9b8a7c6d-5e4f-4a3b-8c2d-1e0f9a8b7c6d",
                             "score": 9, "note": "Edited on another device", "created_at": "2026-12-10T07:45:00Z"}}}
```

Further rules:

- **Per user.** `client_id` and `operation_id` are unique per user (`UNIQUE(user_id, client_id)` and `UNIQUE(user_id, operation_id)`), and every lookup is filtered by the signed-in user. Another user's `client_id` behaves as unknown, and sending another user's `operation_id` never returns their acknowledgement.
- **The other routes.** `POST /moods` gives a new entry a random `client_id` and revision 1. `PUT /moods/{id}` adds 1 to the revision, so a sync update based on the older revision gets a 409.
- **Deleting.** `DELETE /moods/{id}` removes the entry but keeps its stored acknowledgements (there are no tombstones): an operation for it sent again still gets its stored response, and a new create with the same `client_id` creates the entry again.
- **Retention.** Acknowledgements are kept for the life of the database file, a course simplification; resetting the database deletes them, and so does the seed command's `--reset` for its account. A production service keeps them at least as long as a client may retry an operation.

### Database schema changes

The tables are created on startup with SQLAlchemy's `create_all`, which adds missing tables but **never changes existing ones**. There are no migrations. So on startup the server first compares an existing database file with `app/models.py`. If a table lacks a column (for example a `mood_tracker.db` created before `client_id` and `revision` were added), the server stops with the reset instructions below instead of failing on the first request, and leaves the file untouched. The seed command does the same.

To reset the database (this deletes every account, entry and stored acknowledgement in it), in the `mood-tracker-api` directory:

```bash
# 1. Stop the server: Ctrl+C in its terminal.

# 2. Delete the database file (rm also works in Windows PowerShell):
rm mood_tracker.db

# 3. Start the server again; it creates the new tables:
uvicorn app.main:app --reload

# 4. In a second terminal (same directory, virtual environment active),
#    re-create the demo account:
SEED_PASSWORD='choose-a-password' python -m app.seed --email demo@example.com
```

On Windows PowerShell, step 4 is `$env:SEED_PASSWORD = "choose-a-password"` followed by `python -m app.seed --email demo@example.com`. If `DATABASE_URL` points to another file, delete that file instead. An app that synced with the old file still holds entries the new one does not have, and its next update to such an entry gets 404; clear the app's data after a reset (for example, uninstall it).

### CORS (browsers only)

CORS rules apply only to apps running in a browser (Flutter web). Android, iOS and desktop apps are not affected.

The configuration in `app/main.py` is meant for **local development**: it allows pages served from `http://localhost`, `http://127.0.0.1` or `http://[::1]` on any port, which covers the random port of `flutter run -d chrome`. Any other origin, such as a web build on a real domain, must be listed explicitly in `CORS_ORIGINS`. Cookies are not used (the token travels in the `Authorization` header), so credentials are not allowed.

## Example curl Commands

Start the server, then run these from another terminal. They use synthetic data.

```bash
# Health check
curl http://localhost:8000/

# Register
curl -X POST http://localhost:8000/auth/register \
  -H "Content-Type: application/json" \
  -d '{"email": "student@example.com", "username": "student1", "password": "secret123"}'

# Log in (form data, not JSON; the "username" field holds the email)
curl -X POST http://localhost:8000/auth/login \
  -d "username=student@example.com&password=secret123"
```

Save the tokens from the login response:

```bash
export TOKEN="paste-the-access-token-here"
export REFRESH="paste-the-refresh-token-here"
```

```bash
# Refresh (JSON body)
curl -X POST http://localhost:8000/auth/refresh \
  -H "Content-Type: application/json" \
  -d "{\"refresh_token\": \"$REFRESH\"}"

# Current user
curl http://localhost:8000/auth/me -H "Authorization: Bearer $TOKEN"

# Create an entry
curl -X POST http://localhost:8000/moods \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"score": 8, "note": "Had a good day in the lab"}'

# List entries (all; first page of 10; one UTC day; from midnight in Poland in winter)
curl http://localhost:8000/moods -H "Authorization: Bearer $TOKEN"
curl "http://localhost:8000/moods?skip=0&limit=10" -H "Authorization: Bearer $TOKEN"
curl "http://localhost:8000/moods?date_from=2026-12-07&date_to=2026-12-07" -H "Authorization: Bearer $TOKEN"
curl "http://localhost:8000/moods?date_from=2026-12-07T00:00:00%2B01:00" -H "Authorization: Bearer $TOKEN"

# One entry, replace it, delete it
curl http://localhost:8000/moods/1 -H "Authorization: Bearer $TOKEN"
curl -X PUT http://localhost:8000/moods/1 \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"score": 9, "note": "Even better than I thought"}'
curl -X DELETE http://localhost:8000/moods/1 -H "Authorization: Bearer $TOKEN"

# Statistics
curl http://localhost:8000/moods/stats/summary -H "Authorization: Bearer $TOKEN"
```

Offline sync. Any UUIDs work; make new ones with `python -c "import uuid; print(uuid.uuid4())"`.

```bash
# Create an entry with the app's UUID: 201. Run the same command again: the same
# 201 and body (a replay), and still one entry.
curl -X PUT http://localhost:8000/moods/by-client-id/0e7a1d2c-8b1f-4c1e-9f00-5d6b3a2e4f10 \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"operation_id": "6f1c2a8e-3b4d-4e5f-9a0b-1c2d3e4f5a6b", "base_revision": null, "score": 7, "note": "Recorded on the train, offline", "created_at": "2026-12-10T07:45:00Z"}'

# Update it from revision 1 with a new operation: 200 and revision 2
curl -X PUT http://localhost:8000/moods/by-client-id/0e7a1d2c-8b1f-4c1e-9f00-5d6b3a2e4f10 \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"operation_id": "9b8a7c6d-5e4f-4a3b-8c2d-1e0f9a8b7c6d", "base_revision": 1, "score": 9, "note": "Edited on another device"}'

# Another device, still at revision 1: 409 revision_conflict with the server's entry
curl -X PUT http://localhost:8000/moods/by-client-id/0e7a1d2c-8b1f-4c1e-9f00-5d6b3a2e4f10 \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"operation_id": "3c4d5e6f-7a8b-4c9d-8e0f-1a2b3c4d5e6f", "base_revision": 1, "score": 2, "note": "Edited offline"}'
```

## Connecting from Flutter

Which address reaches the server depends on where the app runs. The default command, `uvicorn app.main:app --reload`, accepts connections from this computer only, which is enough for every case except a physical device.

| Where the app runs | Base URL | Notes |
|---|---|---|
| iOS Simulator, macOS desktop | `http://localhost:8000` | Use the name `localhost`, not `127.0.0.1`. Apple's documentation for `NSAllowsLocalNetworking` says that from iOS 17 and macOS 14, App Transport Security no longer allows connections to IP addresses by default, while unqualified names such as `localhost` are still allowed. |
| Flutter web, Windows or Linux desktop | `http://localhost:8000` | Flutter web is allowed by the [CORS](#cors-browsers-only) rule for localhost. |
| Android Emulator | `http://10.0.2.2:8000` | Inside the emulator, `localhost` is the emulator itself; `10.0.2.2` is your computer. Needs a cleartext-HTTP exception in the debug build only. |
| Physical device | `http://<your computer's LAN address>:8000`, e.g. `http://192.168.1.42:8000` | Start the server with `uvicorn app.main:app --host 0.0.0.0 --reload`; the phone and the computer must be on the same network. Android needs the debug-only cleartext-HTTP exception; an iPhone needs a debug-only App Transport Security exception. |

Use `--host 0.0.0.0` only while a physical device must reach the server: it makes the API, with its public development `SECRET_KEY`, reachable from the whole network. The server speaks plain HTTP, which is acceptable for local development only; never ship a release build with a cleartext exception.

## Licence

Educational material for the Multiplatform Mobile Software Engineering in Practice course at AGH University of Krakow.
