"""The classroom seed command (python -m app.seed)."""

from datetime import datetime, timezone

import pytest
from pydantic import ValidationError

import app.seed
from app.models import MoodEntry, User
from app.seed import SAMPLE_ENTRIES, SeedError, main, seed

EMAIL = "demo@example.com"
SEED_PASSWORD = "synthetic-demo-pass"


def test_seed_creates_account_and_entries(client, login, db):
    result = seed(db, EMAIL, SEED_PASSWORD, "demo")
    assert result.user_created
    assert result.entries_added == result.entries_total == len(SAMPLE_ENTRIES)

    token = login(email=EMAIL, password=SEED_PASSWORD).json()["access_token"]
    listing = client.get("/moods", headers={"Authorization": f"Bearer {token}"}).json()
    assert listing["total"] == len(SAMPLE_ENTRIES)
    now = datetime.now(timezone.utc)
    for entry in listing["entries"]:
        assert entry["created_at"].endswith("Z")
        assert datetime.fromisoformat(entry["created_at"]) < now
        assert 1 <= entry["score"] <= 10


def test_seed_is_idempotent(db):
    seed(db, EMAIL, SEED_PASSWORD, "demo")
    again = seed(db, EMAIL, SEED_PASSWORD, "demo")
    assert not again.user_created
    assert again.password_matches
    assert again.entries_added == 0
    assert db.query(User).count() == 1
    assert db.query(MoodEntry).count() == len(SAMPLE_ENTRIES)


def test_seed_keeps_an_existing_password(db, login):
    seed(db, EMAIL, SEED_PASSWORD, "demo")
    again = seed(db, EMAIL, "a-different-password", "demo")
    assert not again.password_set
    assert not again.password_matches
    assert login(email=EMAIL, password=SEED_PASSWORD).status_code == 200


def test_seed_reset_sets_password_and_replaces_entries(client, db, login):
    seed(db, EMAIL, SEED_PASSWORD, "demo")
    token = login(email=EMAIL, password=SEED_PASSWORD).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}
    client.post("/moods", json={"score": 2, "note": "Added by a student"}, headers=headers)
    assert db.query(MoodEntry).count() == len(SAMPLE_ENTRIES) + 1

    result = seed(db, EMAIL, "new-synthetic-pass", "demo", reset=True)
    assert result.password_set
    assert result.entries_total == len(SAMPLE_ENTRIES)
    assert login(email=EMAIL, password="new-synthetic-pass").status_code == 200
    assert login(email=EMAIL, password=SEED_PASSWORD).status_code == 401


def test_seed_applies_registration_rules(db):
    with pytest.raises(ValidationError):
        seed(db, EMAIL, "short", "demo")
    with pytest.raises(ValidationError):
        seed(db, EMAIL, "a" * 73, "demo")


def test_seed_refuses_a_username_of_another_account(register, db):
    register(username="demo")
    with pytest.raises(SeedError):
        seed(db, EMAIL, SEED_PASSWORD, "demo")


@pytest.fixture
def seed_cli(monkeypatch, engine, session_factory):
    """Run main() against the test database."""
    monkeypatch.setattr(app.seed, "engine", engine)
    monkeypatch.setattr(app.seed, "SessionLocal", session_factory)
    for name in ("SEED_EMAIL", "SEED_USERNAME", "SEED_PASSWORD"):
        monkeypatch.delenv(name, raising=False)
    return main


def test_cli_with_environment_variables(seed_cli, monkeypatch, capsys, db):
    monkeypatch.setenv("SEED_EMAIL", EMAIL)
    monkeypatch.setenv("SEED_PASSWORD", SEED_PASSWORD)
    assert seed_cli([]) == 0
    output = capsys.readouterr()
    assert "Created account demo@example.com" in output.out
    assert SEED_PASSWORD not in output.out + output.err
    assert db.query(User).one().username == "demo"

    assert seed_cli([]) == 0
    assert "kept unchanged" in capsys.readouterr().out


def test_cli_with_arguments(seed_cli, capsys, db):
    assert seed_cli(["--email", EMAIL, "--password", SEED_PASSWORD, "--username", "teacher"]) == 0
    assert db.query(User).one().username == "teacher"


def test_cli_requires_a_password(seed_cli, monkeypatch):
    monkeypatch.setattr("sys.stdin.isatty", lambda: False)
    with pytest.raises(SystemExit) as exit_info:
        seed_cli(["--email", EMAIL])
    assert exit_info.value.code == 2


def test_cli_reports_an_invalid_password(seed_cli, capsys):
    assert seed_cli(["--email", EMAIL, "--password", "short"]) == 1
    assert "Invalid password" in capsys.readouterr().err
