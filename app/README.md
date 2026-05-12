# sample-api

Reference FastAPI workload for the platform. Kept intentionally small so the
interesting engineering lives in the surrounding infrastructure.

## Run locally

```bash
pip install -e ".[dev]"
uvicorn src.main:app --reload --port 8080
```

## Test

```bash
pytest --cov=src --cov-fail-under=80
```

## Endpoints

| Method | Path            | Purpose                                |
|--------|-----------------|----------------------------------------|
| GET    | `/`             | Landing / version metadata             |
| GET    | `/health/live`  | Liveness probe (k8s will restart pod)  |
| GET    | `/health/ready` | Readiness probe (k8s traffic gating)   |
| GET    | `/api/greet`    | Sample business endpoint               |
| GET    | `/metrics`      | Prometheus exposition format           |
