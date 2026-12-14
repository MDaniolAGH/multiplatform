"""
Shared test fixtures.

The tests never touch mood_tracker.db. Each test session gets its own
temporary SQLite file, which replaces the app's database through
FastAPI's dependency override for `get_db`. Every table is emptied after
each test, so tests do not depend on each other.
"""

import os

# Before the app is imported: point its default engine at an in-memory
# database, so that no code path can reach mood_tracker.db by accident.
os.environ["DATABASE_URL"] = "sqlite://"

import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402
from sqlalchemy import create_engine  # noqa: E402
from sqlalchemy.orm import sessionmaker  # noqa: E402

import app.auth  # noqa: E402
from app.database import Base, get_db  # noqa: E402
from app.main import app as fastapi_app  # noqa: E402

# Synthetic credentials used throughout the tests.
PASSWORD = "secret123"


@pytest.fixture(scope="session")
def engine(tmp_path_factory):
    db_file = tmp_path_factory.mktemp("db") / "test.db"
    engine = create_engine(
        f"sqlite:///{db_file}", connect_args={"check_same_thread": False}
    )
    Base.metadata.create_all(bind=engine)
    yield engine
    engine.dispose()


@pytest.fixture(scope="session")
def session_factory(engine):
    return sessionmaker(autocommit=False, autoflush=False, bind=engine)


@pytest.fixture(scope="session", autouse=True)
def fast_bcrypt():
    """Use bcrypt's minimum cost (4) to keep the suite fast; one test checks the real cost."""
    patch = pytest.MonkeyPatch()
    patch.setattr(app.auth, "BCRYPT_ROUNDS", 4)
    yield
    patch.undo()


@pytest.fixture(autouse=True)
def empty_tables(engine):
    yield
    with engine.begin() as conn:
        for table in reversed(Base.metadata.sorted_tables):
            conn.execute(table.delete())


@pytest.fixture
def db(session_factory):
    session = session_factory()
    yield session
    session.close()


@pytest.fixture
def client(session_factory):
    def override_get_db():
        session = session_factory()
        try:
            yield session
        finally:
            session.close()

    fastapi_app.dependency_overrides[get_db] = override_get_db
    yield TestClient(fastapi_app)
    fastapi_app.dependency_overrides.clear()


@pytest.fixture
def register(client):
    """Return a function that registers a user and returns the response."""
    def _register(email="ala@example.com", username="ala", password=PASSWORD):
        return client.post(
            "/auth/register",
            json={"email": email, "username": username, "password": password},
        )
    return _register


@pytest.fixture
def login(client):
    """Return a function that logs in with the OAuth2 password form."""
    def _login(email="ala@example.com", password=PASSWORD):
        return client.post("/auth/login", data={"username": email, "password": password})
    return _login


@pytest.fixture
def tokens(register, login):
    """Register the default user and return its token pair."""
    assert register().status_code == 201
    response = login()
    assert response.status_code == 200
    return response.json()


@pytest.fixture
def auth_headers(tokens):
    return {"Authorization": f"Bearer {tokens['access_token']}"}


@pytest.fixture
def other_headers(register, login):
    """Headers for a second, unrelated user."""
    assert register(email="bob@example.com", username="bob").status_code == 201
    token = login(email="bob@example.com").json()["access_token"]
    return {"Authorization": f"Bearer {token}"}
