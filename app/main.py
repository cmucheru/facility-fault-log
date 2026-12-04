"""Facility Fault Log: report and track equipment faults. Holds no patient data."""
import html
import os
import secrets
import time
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Literal

from fastapi import Depends, FastAPI, Header, HTTPException, Request, Response
from fastapi.responses import HTMLResponse
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Gauge, Histogram, generate_latest
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool
from pydantic import BaseModel, ConfigDict, Field

SCHEMA = Path(__file__).resolve().parent.parent / "db" / "schema.sql"

REQUESTS = Counter("http_requests_total", "HTTP requests", ["method", "route", "status"])
LATENCY = Histogram("http_request_duration_seconds", "Request duration", ["route"])
DB_UP = Gauge("app_database_up", "1 if the database answers a query, else 0")


class FaultIn(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    facility: str = Field(min_length=2, max_length=100)
    equipment: str = Field(min_length=2, max_length=100)
    description: str = Field(min_length=5, max_length=1000)
    severity: Literal["low", "medium", "high"] = "medium"


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Fail at startup, not on the first request, if configuration is missing.
    database_url = os.environ["DATABASE_URL"]
    app.state.api_token = os.environ["API_TOKEN"]
    if len(app.state.api_token) < 16:
        raise RuntimeError("API_TOKEN must be at least 16 characters")
    with ConnectionPool(database_url, min_size=1, max_size=5, timeout=3,
                        check=ConnectionPool.check_connection,
                        kwargs={"row_factory": dict_row}) as pool:
        pool.wait(timeout=30)
        with pool.connection() as conn:
            conn.execute(SCHEMA.read_text())
        app.state.pool = pool
        yield


app = FastAPI(title="Facility Fault Log", lifespan=lifespan)


@app.middleware("http")
async def record_metrics(request: Request, call_next):
    start = time.perf_counter()
    status = 500
    try:
        response = await call_next(request)
        status = response.status_code
        return response
    finally:
        # Use the route template (/api/faults/{fault_id}) so label values stay bounded.
        route = getattr(request.scope.get("route"), "path", "unmatched")
        REQUESTS.labels(request.method, route, str(status)).inc()
        LATENCY.labels(route).observe(time.perf_counter() - start)


def require_token(request: Request, x_api_token: str = Header(default="")):
    if not secrets.compare_digest(x_api_token.encode(), request.app.state.api_token.encode()):
        raise HTTPException(status_code=401, detail="invalid or missing API token")


def query(sql: str, params: tuple = ()) -> list[dict]:
    with app.state.pool.connection() as conn:
        return conn.execute(sql, params).fetchall()


def database_ok() -> bool:
    try:
        query("SELECT 1")
        return True
    except Exception:
        return False


@app.get("/healthz")
def healthz():
    """Liveness: the process is serving. Reports which release is running."""
    return {"status": "ok", "version": os.getenv("APP_VERSION", "dev")}


@app.get("/readyz")
def readyz():
    """Readiness: the process can also reach its database."""
    if not database_ok():
        raise HTTPException(status_code=503, detail="database unavailable")
    return {"status": "ready"}


@app.get("/metrics")
def metrics():
    DB_UP.set(1 if database_ok() else 0)
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/api/faults")
def list_faults():
    return query("SELECT * FROM faults ORDER BY id DESC LIMIT 100")


@app.post("/api/faults", status_code=201, dependencies=[Depends(require_token)])
def create_fault(fault: FaultIn):
    return query(
        "INSERT INTO faults (facility, equipment, description, severity) "
        "VALUES (%s, %s, %s, %s) RETURNING *",
        (fault.facility, fault.equipment, fault.description, fault.severity),
    )[0]


@app.post("/api/faults/{fault_id}/resolve", dependencies=[Depends(require_token)])
def resolve_fault(fault_id: int):
    rows = query(
        "UPDATE faults SET resolved_at = COALESCE(resolved_at, now()) "
        "WHERE id = %s RETURNING *",
        (fault_id,),
    )
    if not rows:
        raise HTTPException(status_code=404, detail="fault not found")
    return rows[0]


@app.get("/app", response_class=HTMLResponse)
def page():
    rows = "".join(
        "<tr>" + "".join(
            f"<td>{html.escape(str(value))}</td>"
            for value in (r["id"], r["facility"], r["equipment"], r["description"],
                          r["severity"], "resolved" if r["resolved_at"] else "open")
        ) + "</tr>"
        for r in list_faults()
    )
    return (
        "<!doctype html><html lang='en'><meta charset='utf-8'>"
        "<meta name='viewport' content='width=device-width,initial-scale=1'>"
        "<title>Facility Fault Log</title>"
        "<style>body{font-family:system-ui;margin:2rem}table{border-collapse:collapse}"
        "td,th{border:1px solid #ccc;padding:.4rem .6rem;text-align:left}</style>"
        "<h1>Facility Fault Log</h1><table><tr><th>ID</th><th>Facility</th><th>Equipment</th>"
        f"<th>Description</th><th>Severity</th><th>Status</th></tr>{rows}</table><p>Release {html.escape(os.getenv('APP_VERSION', 'dev')[:7])}</p></html>"
    )
