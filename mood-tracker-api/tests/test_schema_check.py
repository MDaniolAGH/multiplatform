"""
The startup check: an old-schema database file stops the server (and the
seed script) with the reset instructions, instead of failing on the first
request, and is left untouched.
"""

import logging

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, inspect
from sqlalchemy.orm import sessionmaker

import app.main
import app.seed
from app.main import app as fastapi_app
from app.models import OutdatedSchemaError, check_schema

# The schema created by the backend as fixed on 2026-12-08 (before client_id,
# revision and applied_operations), as SQLAlchemy's create_all wrote it.
OLD_SCHEMA = [
    """CREATE TABLE users (
        id INTEGER NOT NULL,
        email VARCHAR(255) NOT NULL,
        username VARCHAR(100) NOT NULL,
        hashed_password VARCHAR(255) NOT NULL,
        created_at DATETIME NOT NULL,
        PRIMARY KEY (id)
    )""",
    "CREATE UNIQUE INDEX ix_users_email ON users (email)",
    "CREATE UNIQUE INDEX ix_users_username ON users (username)",
    "CREATE INDEX ix_users_id ON users (id)",
    """CREATE TABLE mood_entries (
        id INTEGER NOT NULL,
        user_id INTEGER NOT NULL,
        score INTEGER NOT NULL,
        note TEXT,
        created_at DATETIME NOT NULL,
        PRIMARY KEY (id),
        FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE
    )""",
    "CREATE INDEX ix_mood_entries_id ON mood_entries (id)",
    # Synthetic data only.
    "INSERT INTO users VALUES (1, 'old@example.com', 'old', 'not-a-real-hash', '2026-12-08 10:00:00')",
    "INSERT INTO mood_entries VALUES (1, 1, 6, 'Synthetic entry', '2026-12-08 11:00:00')",
]


@pytest.fixture
def old_database(tmp_path):
    engine = create_engine(f"sqlite:///{tmp_path / 'mood_tracker.db'}")
    with engine.begin() as conn:
        for statement in OLD_SCHEMA:
            conn.exec_driver_sql(statement)
    yield engine
    engine.dispose()


def _assert_untouched(engine):
    assert sorted(inspect(engine).get_table_names()) == ["mood_entries", "users"]
    with engine.connect() as conn:
        assert conn.exec_driver_sql("SELECT count(*) FROM mood_entries").scalar_one() == 1


def test_an_old_schema_is_reported_with_the_reset_instructions(old_database):
    with pytest.raises(OutdatedSchemaError) as info:
        check_schema(old_database)
    message = str(info.value)
    assert "table mood_entries has no column(s) client_id, revision, last_operation_id" in message
    assert "users" not in message.split("older version of this server:")[1].split("create_all")[0]
    assert f"rm {old_database.url.database}" in message
    assert "uvicorn app.main:app --reload" in message
    assert "python -m app.seed --email demo@example.com" in message
    _assert_untouched(old_database)


def test_current_and_new_databases_pass(engine, tmp_path):
    check_schema(engine)  # the test database, created from the current models
    new = create_engine(f"sqlite:///{tmp_path / 'new.db'}")
    check_schema(new)  # an empty file: create_all will build it
    new.dispose()


def test_the_server_stops_on_an_old_database(old_database, monkeypatch, caplog):
    monkeypatch.setattr(app.main, "engine", old_database)
    with caplog.at_level(logging.ERROR, logger="uvicorn.error"):
        with pytest.raises(OutdatedSchemaError):
            with TestClient(fastapi_app):
                pass  # startup (the lifespan) must fail before any request
    assert "has no column(s) client_id" in caplog.text
    assert "rm " in caplog.text
    _assert_untouched(old_database)  # create_all did not run


def test_the_server_starts_on_a_new_database(tmp_path, monkeypatch):
    new = create_engine(f"sqlite:///{tmp_path / 'new.db'}")
    monkeypatch.setattr(app.main, "engine", new)
    with TestClient(fastapi_app) as client:
        assert client.get("/").status_code == 200
    assert {"users", "mood_entries", "applied_operations"} <= set(inspect(new).get_table_names())
    check_schema(new)
    new.dispose()


def test_the_seed_script_refuses_an_old_database(old_database, monkeypatch, capsys):
    monkeypatch.setattr(app.seed, "engine", old_database)
    monkeypatch.setattr(app.seed, "SessionLocal", sessionmaker(bind=old_database))
    exit_code = app.seed.main(["--email", "demo@example.com", "--password", "synthetic-demo-pass"])
    assert exit_code == 1
    assert "has no column(s) client_id" in capsys.readouterr().err
    _assert_untouched(old_database)
