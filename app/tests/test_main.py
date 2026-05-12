"""Smoke tests for the sample API."""
from __future__ import annotations

from fastapi.testclient import TestClient

from src.main import app

client = TestClient(app)


def test_root() -> None:
    r = client.get("/")
    assert r.status_code == 200
    body = r.json()
    assert body["app"] == "sample-api"
    assert "env" in body
    assert "version" in body


def test_liveness() -> None:
    assert client.get("/health/live").status_code == 200


def test_readiness() -> None:
    assert client.get("/health/ready").status_code == 200


def test_greet_default() -> None:
    r = client.get("/api/greet")
    assert r.status_code == 200
    assert r.json() == {"message": "Hello, world!"}


def test_greet_named() -> None:
    r = client.get("/api/greet", params={"name": "Kiro"})
    assert r.status_code == 200
    assert r.json() == {"message": "Hello, Kiro!"}


def test_metrics_exposes_prometheus() -> None:
    # Warm the counter first so /metrics has something meaningful.
    client.get("/api/greet")
    r = client.get("/metrics")
    assert r.status_code == 200
    assert "http_requests_total" in r.text
    assert "http_request_duration_seconds" in r.text
