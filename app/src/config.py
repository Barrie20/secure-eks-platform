"""Runtime configuration.

Rules:
- No secrets in code, no secrets in env defaults. Real secrets arrive via
  External Secrets Operator -> Kubernetes Secret -> env var.
- Twelve-factor: configuration comes from the environment.
"""
from __future__ import annotations

import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Settings:
    app_name: str = os.getenv("APP_NAME", "sample-api")
    env: str = os.getenv("APP_ENV", "local")
    log_level: str = os.getenv("LOG_LEVEL", "INFO")
    otlp_endpoint: str | None = os.getenv("OTEL_EXPORTER_OTLP_ENDPOINT")
    # Feature flag example: lets us demo progressive delivery without code changes.
    feature_greeting_v2: bool = os.getenv("FEATURE_GREETING_V2", "false").lower() == "true"


settings = Settings()
