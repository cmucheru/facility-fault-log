# Facility Fault Log

A small web application for reporting equipment faults in health facilities,
backed by PostgreSQL. It holds no patient data.

AI assistance: Claude generated the initial application, schema, tests and this README.

## Run locally

Requires Python 3.11 or newer and a running PostgreSQL.

```bash
psql -d postgres -c "CREATE ROLE faultlog LOGIN PASSWORD 'choose-a-password';"
psql -d postgres -c "CREATE DATABASE faultlog OWNER faultlog;"
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
export DATABASE_URL=postgresql://faultlog:choose-a-password@127.0.0.1:5432/faultlog
export API_TOKEN=$(openssl rand -hex 24)
uvicorn app.main:app --port 8000
```

Open http://127.0.0.1:8000/app

## Test

Create a separate database, point `DATABASE_URL` at it, then run `python -m pytest`.

## API

| Method and path | Token | Purpose |
|---|---|---|
| GET /app | no | Fault list page |
| GET /api/faults | no | Latest 100 faults |
| POST /api/faults | yes | Report a fault |
| POST /api/faults/{id}/resolve | yes | Mark a fault resolved |
| GET /healthz, /readyz | no | Liveness and database readiness |
| GET /metrics | no | Application metrics |

Send the token in the `X-API-Token` header.

## Run with Docker

```bash
cp .env.example .env
docker compose up -d --build
curl http://127.0.0.1:8000/readyz
```

Replace both values in `.env` before starting. The app is published on 127.0.0.1:8000 only,
and the database is not published to the host.

`docker compose down` keeps the database volume; `docker compose down -v` deletes the data.
