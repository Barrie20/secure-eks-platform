# syntax=docker/dockerfile:1.7
# -----------------------------------------------------------------------------
# Multi-stage build: build deps in a fat image, ship a minimal slim runtime.
# Why:
#   * Smaller surface area = fewer CVEs (slim has ~80% fewer packages than full).
#   * Non-root UID = Kyverno policy `disallow-privileged` will allow the pod.
#   * Pinned base image version = reproducible builds.
#   * Read-only filesystem compatible.
# -----------------------------------------------------------------------------

ARG PYTHON_VERSION=3.11.9

# Stage 1: builder (has pip, compilers if needed for C extensions)
FROM python:${PYTHON_VERSION}-slim-bookworm AS builder

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /build

COPY pyproject.toml ./
COPY src ./src

# Install all dependencies into a virtual environment for clean copy.
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"
RUN pip install .

# Stage 2: runtime (slim - minimal OS, no compilers, no dev tools)
FROM python:${PYTHON_VERSION}-slim-bookworm AS runtime

# Security: create non-root user
RUN groupadd -r appuser && useradd -r -g appuser -d /app -s /sbin/nologin appuser

# Copy virtual environment from builder
COPY --from=builder /opt/venv /opt/venv
COPY --from=builder /build/src /app/src

ENV PATH="/opt/venv/bin:$PATH" \
    PYTHONPATH=/app \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    APP_ENV=prod \
    LOG_LEVEL=INFO

WORKDIR /app

# Run as non-root (UID 65532 equivalent)
USER appuser:appuser

EXPOSE 8080

# Health check for container orchestrators that support it
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8080/health/live')" || exit 1

ENTRYPOINT ["uvicorn", "src.main:app", "--host", "0.0.0.0", "--port", "8080"]
