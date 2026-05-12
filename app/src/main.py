"""FastAPI entrypoint.

Endpoints:
- GET /             -> landing
- GET /health/live  -> liveness probe (is the process up?)
- GET /health/ready -> readiness probe (is it safe to send traffic?)
- GET /api/greet    -> sample business endpoint
- GET /metrics      -> Prometheus metrics

Why separate liveness vs readiness:
- liveness failing  -> kubelet restarts the pod (process wedged)
- readiness failing -> service stops sending traffic (dependency down, warming up)
Getting this wrong is the single most common cause of self-inflicted outages on k8s.
"""
from __future__ import annotations

import time
from typing import Any

import structlog
from fastapi import FastAPI, Response
from opentelemetry.instrumentation.fastapi import FastAPIInstrumentor
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

from .config import settings
from .logging_setup import configure_logging

configure_logging()
log = structlog.get_logger()

REQUESTS = Counter(
    "http_requests_total",
    "Total HTTP requests",
    labelnames=("method", "path", "status"),
)
LATENCY = Histogram(
    "http_request_duration_seconds",
    "HTTP request latency in seconds",
    labelnames=("method", "path"),
    # Buckets chosen for a typical web API; adjust in prod once you see real p99.
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10),
)

app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    # Disable default docs in non-local envs. Discoverable docs = larger attack surface.
    docs_url="/docs" if settings.env == "local" else None,
    redoc_url=None,
    openapi_url="/openapi.json" if settings.env == "local" else None,
)

FastAPIInstrumentor.instrument_app(app)


@app.middleware("http")
async def observe(request: Any, call_next: Any) -> Response:
    start = time.perf_counter()
    response: Response = await call_next(request)
    elapsed = time.perf_counter() - start
    path = request.url.path
    LATENCY.labels(request.method, path).observe(elapsed)
    REQUESTS.labels(request.method, path, str(response.status_code)).inc()
    log.info(
        "request",
        method=request.method,
        path=path,
        status=response.status_code,
        duration_ms=round(elapsed * 1000, 2),
    )
    return response


@app.get("/")
def root() -> dict[str, str]:
    return {"app": settings.app_name, "env": settings.env, "version": "0.1.0"}


@app.get("/health/live")
def live() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/health/ready")
def ready() -> dict[str, str]:
    # In real services, check DB/cache/downstream here. Return 503 if any required
    # dependency is down. Do NOT check optional dependencies in readiness; that
    # creates cascading unavailability.
    return {"status": "ready"}


@app.get("/api/greet")
def greet(name: str = "world") -> dict[str, str]:
    if settings.feature_greeting_v2:
        return {"message": f"Hello, {name}! (v2)"}
    return {"message": f"Hello, {name}!"}


@app.get("/metrics")
def metrics() -> Response:
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)
