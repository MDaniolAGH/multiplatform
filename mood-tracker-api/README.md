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
│   ├── models.py           # ORM models (User, MoodEntry), UTC date-time column
│   ├── schemas.py          # Pydantic request/response schemas
│   ├── auth.py             # Password hashing, JWT, auth dependency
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

On startup the server creates `mood_tracker.db` in the current directory if it does not exist, and prints a warning while `SECRET_KEY` is the development default.

### 4. Create a demo account (optional)

For classes, create one synthetic account with eight synthetic mood entries (invented notes, spread over the last nine days). The password is never stored in the code: pass it in an environment variable, as an argument, or type it when asked.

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
| `--reset` | | Set the password again and replace the account's entries with the synthetic ones |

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

Request rules:

- **email**: a valid address, unique. **username**: 3 to 100 characters, unique.
- **password**: at least 6 characters and **at most 72 bytes in UTF-8**, the limit of bcrypt. ASCII characters take 1 byte, Polish letters such as `ą` take 2, emoji take 4. A longer password is rejected with 422 (error type `password_too_long`); it is never silently shortened.
- **score**: integer from 1 to 10. **note**: optional string of at most 2000 characters, or `null`.
- **PUT** replaces the entry: `score` is required, and an omitted `note` becomes `null`. `created_at` never changes.
- **skip**: at least 0 (default 0). **limit**: 1 to 200 (default 50). `total` counts all entries matching the date filters, before `skip` and `limit`.
- **date_from** / **date_to** (inclusive): see [Dates and times](#dates-and-times-utc).
- Entry IDs are integers assigned by the server; `created_at` is set by the server when the entry is stored.

Response bodies:

```jsonc
// User
{"id": 1, "email": "student@example.com", "username": "student1", "created_at": "2026-12-07T23:29:24.415503Z"}

// Token
{"access_token": "eyJ...", "refresh_token": "eyJ...", "token_type": "bearer"}

// Mood
{"id": 7, "score": 8, "note": "Had a good day in the lab", "created_at": "2026-12-07T23:29:24.415503Z"}

// Stats: averages are rounded to 2 decimal places; date_from / date_to are the
// created_at of the oldest and newest entry. With no entries: 0 and nulls.
{"total_entries": 3, "average_score": 6.67, "min_score": 4, "max_score": 9,
 "date_from": "2026-12-01T08:15:00Z", "date_to": "2026-12-07T23:29:24.415503Z"}
```

Entries are listed newest first (by `created_at`).

### Errors

Errors raised by the routes have a string `detail`:

| Status | `detail` | When |
|---|---|---|
| 400 | `Email already registered` / `Username already taken` | Registration with an existing email or username (`Email or username already registered` if two such registrations arrive at the same moment) |
| 401 | `Not authenticated` | No `Authorization: Bearer ...` header |
| 401 | `Could not validate credentials` | The token is malformed, has a bad signature, has expired, is the wrong type (a refresh token sent as an access token, or the reverse), or its user no longer exists. Also from `/auth/refresh` for a bad refresh token. |
| 401 | `Incorrect email or password` | Login only |
| 404 | `Mood entry not found` | The ID does not exist **or belongs to another user** (the API does not reveal which) |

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

### Database schema changes

The tables are created on startup with SQLAlchemy's `create_all`, which adds missing tables but **never changes existing ones**. There are no migrations. After a change to `app/models.py`, stop the server, delete `mood_tracker.db` and start again (then rerun the seed command if you need the demo account).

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
