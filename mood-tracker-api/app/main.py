"""
Mood Tracker API -- main application entry point.

Run with:
    uvicorn app.main:app --reload

Interactive docs available at:
    http://localhost:8000/docs     (Swagger UI)
    http://localhost:8000/redoc    (ReDoc)
"""

import json
import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.encoders import jsonable_encoder
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.config import CORS_ORIGINS, DEV_SECRET_KEY, SECRET_KEY
from app.database import Base, engine
from app.models import OutdatedSchemaError, check_schema
from app.routers import auth_router, mood_router

# Messages logged here appear in the uvicorn console output.
logger = logging.getLogger("uvicorn.error")


# ---------------------------------------------------------------------------
# Application lifespan (startup / shutdown)
# ---------------------------------------------------------------------------

@asynccontextmanager
async def lifespan(app: FastAPI):
    """
    Code before `yield` runs on startup; code after runs on shutdown.

    On startup we create all database tables that do not yet exist.
    `create_all` never changes an existing table: after a change to
    models.py, delete the database file (or use a migration tool such as
    Alembic, which this teaching project does not). So we first check
    that an existing file matches the models, and stop with the reset
    instructions if it does not, instead of failing on the first request.
    """
    try:
        check_schema(engine)
    except OutdatedSchemaError as exc:
        # Logged in full, so that the instructions are not buried in the
        # traceback that uvicorn prints for a failed startup.
        logger.error("%s", exc)
        raise OutdatedSchemaError("Outdated database file: see the instructions above.") from None
    Base.metadata.create_all(bind=engine)
    if SECRET_KEY == DEV_SECRET_KEY:
        logger.warning(
            "SECRET_KEY is the public development default. "
            "Set the SECRET_KEY environment variable on any server other than your own machine."
        )

    yield  # Application runs here.


# ---------------------------------------------------------------------------
# FastAPI application instance
# ---------------------------------------------------------------------------

app = FastAPI(
    title="Mood Tracker API",
    description=(
        "REST API backend for the Mood Tracker mobile application. "
        "Built as a reference implementation for the "
        "'Multiplatform Mobile Software Engineering in Practice' course at AGH University of Krakow. "
        "All date-times are UTC, written as ISO 8601 with a 'Z' suffix."
    ),
    version="1.2.0",
    lifespan=lifespan,
)


# ---------------------------------------------------------------------------
# CORS middleware (development only)
# ---------------------------------------------------------------------------
# CORS only matters for apps running in a browser (Flutter web). Android,
# iOS and desktop apps do not send an Origin header and are not affected.
#
# `flutter run -d chrome` serves the app from http://localhost:<random port>,
# so we allow localhost and 127.0.0.1 on any port. Origins of a deployed web
# build must be listed explicitly in the CORS_ORIGINS environment variable.
# Credentials (cookies) are not needed: the token travels in the
# Authorization header, which is allowed below.

app.add_middleware(
    CORSMiddleware,
    allow_origins=CORS_ORIGINS,
    allow_origin_regex=r"https?://(localhost|127\.0\.0\.1|\[::1\])(:\d+)?",
    allow_credentials=False,
    allow_methods=["GET", "POST", "PUT", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)


# ---------------------------------------------------------------------------
# Validation errors (422)
# ---------------------------------------------------------------------------

class _SurrogateSafeJSONResponse(JSONResponse):
    """A JSONResponse that falls back to ASCII escapes if UTF-8 encoding fails."""

    def render(self, content) -> bytes:
        try:
            return super().render(content)
        except UnicodeEncodeError:
            return json.dumps(
                content, ensure_ascii=True, allow_nan=False, separators=(",", ":")
            ).encode("ascii")


@app.exception_handler(RequestValidationError)
async def validation_exception_handler(request: Request, exc: RequestValidationError) -> JSONResponse:
    """
    Same 422 body as FastAPI's default handler: {"detail": [ ...errors ]}.

    The only difference: each error echoes the invalid input, and an input
    containing an unpaired surrogate (e.g. "\\ud800" in the JSON) cannot be
    encoded as UTF-8. Escaping it keeps the response a 422 instead of a 500.
    """
    return _SurrogateSafeJSONResponse(
        status_code=422,
        content={"detail": jsonable_encoder(exc.errors())},
    )


# ---------------------------------------------------------------------------
# Route registration
# ---------------------------------------------------------------------------

app.include_router(auth_router.router)
app.include_router(mood_router.router)


# ---------------------------------------------------------------------------
# Health check
# ---------------------------------------------------------------------------

@app.get("/", tags=["Health"])
def health_check() -> dict:
    """
    Simple health-check endpoint.

    Use this to verify that the API is running.
    """
    return {"status": "ok", "message": "Mood Tracker API is running"}
