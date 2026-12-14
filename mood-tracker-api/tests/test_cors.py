"""CORS for browser clients (Flutter web) during local development."""

import pytest


def _preflight(client, origin, method="GET", headers="authorization,content-type"):
    return client.options(
        "/moods",
        headers={
            "Origin": origin,
            "Access-Control-Request-Method": method,
            "Access-Control-Request-Headers": headers,
        },
    )


@pytest.mark.parametrize(
    "origin",
    ["http://localhost:53123", "http://127.0.0.1:8080", "http://localhost", "http://[::1]:5000"],
)
def test_local_development_origins_are_allowed(client, origin):
    response = _preflight(client, origin, method="PUT")
    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == origin
    assert "PUT" in response.headers["access-control-allow-methods"]
    allowed_headers = response.headers["access-control-allow-headers"].lower()
    assert "authorization" in allowed_headers and "content-type" in allowed_headers
    assert "access-control-allow-credentials" not in response.headers


def test_simple_request_from_localhost_gets_the_origin_back(client):
    response = client.get("/", headers={"Origin": "http://localhost:61000"})
    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == "http://localhost:61000"


@pytest.mark.parametrize(
    "origin",
    ["https://evil.example", "http://localhost.evil.example", "http://192.168.1.20:8080"],
)
def test_other_origins_are_refused(client, origin):
    response = _preflight(client, origin)
    assert response.status_code == 400
    assert "access-control-allow-origin" not in response.headers
    simple = client.get("/", headers={"Origin": origin})
    assert "access-control-allow-origin" not in simple.headers
