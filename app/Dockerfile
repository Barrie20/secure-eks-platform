# syntax=docker/dockerfile:1.7
# -----------------------------------------------------------------------------
# Multi-stage build: build deps in a fat image, ship a minimal distroless runtime.
# Why:
#   * Smaller surface area = fewer CVEs.
#   * No shell in the final image = harder for attackers to live off the land.
#   * Non-root UID = Kyverno policy `disallow-privileged` will allow the pod.
# -----------------------------------------------------------------------------

ARG PYTHON_VERSION=3.11.9

# Stage 1: builder (has pip, compilers if needed)
FROM python:${PYTHON_VERSION}-slim-bookworm AS builder

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /build

RUN apt-get update \
 && apt-get install -y --no-install-recommends build-essential \
 && rm -rf /var/lib/apt/lists/*

COPY pyproject.toml ./
COPY src ./src

# Install into a staged prefix so we can copy just what we need.
RUN pip install --prefix=/install .

# Stage 2: runtime (distroless - no shell, no apt, no package manager)
# gcr.io/distroless/python3-debian12 ships Python + minimal libs, nothing else.
FROM gcr.io/distroless/python3-debian12:nonroot AS runtime

# Copy only the installed site-packages and entrypoint bits.
COPY --from=builder /install /usr/local
COPY --from=builder /build/src /app/src

ENV PYTHONPATH=/app \
    APP_ENV=prod \
    LOG_LEVEL=INFO

WORKDIR /app

# Distroless runs as `nonroot` (UID 65532) by default.
USER nonroot:nonroot

EXPOSE 8080

# Distroless has no shell: use exec form.
ENTRYPOINT ["python", "-m", "uvicorn", "src.main:app", "--host", "0.0.0.0", "--port", "8080"]
