"""
Application configuration.

All settings are read from environment variables, with defaults that are
suitable for local development only. A real deployment must set
SECRET_KEY (see README.md, "Environment variables").
"""

import os


# ---- Security ---------------------------------------------------------------
# The default key is public (it is in this file), so anyone could forge
# tokens for a server that uses it. It is acceptable on your own machine
# and nowhere else. Generate a real key with:
#   python -c "import secrets; print(secrets.token_hex(32))"
DEV_SECRET_KEY = "dev-secret-key-change-me-in-production"
SECRET_KEY: str = os.getenv("SECRET_KEY", DEV_SECRET_KEY)
ALGORITHM: str = "HS256"

# Token lifetimes. For classroom demonstrations of token expiry and
# refresh, a short access-token lifetime such as 2 minutes is convenient:
#   ACCESS_TOKEN_EXPIRE_MINUTES=2 uvicorn app.main:app --reload
ACCESS_TOKEN_EXPIRE_MINUTES: int = int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", "30"))
REFRESH_TOKEN_EXPIRE_DAYS: int = int(os.getenv("REFRESH_TOKEN_EXPIRE_DAYS", "7"))

# ---- Database ---------------------------------------------------------------
# SQLite by default: a file called mood_tracker.db in the directory from
# which you start the server.
DATABASE_URL: str = os.getenv("DATABASE_URL", "sqlite:///./mood_tracker.db")

# ---- CORS (browsers only) ---------------------------------------------------
# Pages served from http://localhost or http://127.0.0.1 on any port (for
# example the Flutter web development server) are always allowed; see
# main.py. Extra origins, such as a deployed web build, can be listed here
# as a comma-separated list, e.g.
#   CORS_ORIGINS="https://mood.example.org,https://staging.mood.example.org"
CORS_ORIGINS: list[str] = [
    origin.strip()
    for origin in os.getenv("CORS_ORIGINS", "").split(",")
    if origin.strip()
]
