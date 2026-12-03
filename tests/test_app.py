"""Integration tests against a real PostgreSQL (set DATABASE_URL)."""
import os

import pytest
from fastapi.testclient import TestClient

os.environ.setdefault("API_TOKEN", "test-token-not-a-secret")
from app.main import app  # noqa: E402

AUTH = {"X-API-Token": os.environ["API_TOKEN"]}
FAULT = {"facility": "Clinic A", "equipment": "Autoclave", "description": "Does not heat up"}


@pytest.fixture(scope="module")
def client():
    with TestClient(app) as c:
        yield c


def test_health_and_readiness(client):
    assert client.get("/healthz").json()["status"] == "ok"
    assert client.get("/readyz").status_code == 200


@pytest.mark.parametrize("headers", [{}, {"X-API-Token": "wrong"}])
def test_writes_need_a_valid_token(client, headers):
    assert client.post("/api/faults", json=FAULT, headers=headers).status_code == 401


def test_create_list_resolve(client):
    created = client.post("/api/faults", json=FAULT, headers=AUTH)
    assert created.status_code == 201
    fault_id = created.json()["id"]
    assert any(f["id"] == fault_id for f in client.get("/api/faults").json())
    resolved = client.post(f"/api/faults/{fault_id}/resolve", headers=AUTH)
    assert resolved.json()["resolved_at"] is not None


def test_invalid_input_is_rejected(client):
    bad = {**FAULT, "severity": "urgent"}
    assert client.post("/api/faults", json=bad, headers=AUTH).status_code == 422
    assert client.post("/api/faults/999999999/resolve", headers=AUTH).status_code == 404


def test_html_is_escaped(client):
    client.post("/api/faults", json={**FAULT, "equipment": "<script>x</script>"}, headers=AUTH)
    assert "<script>x" not in client.get("/app").text


def test_metrics_exposed(client):
    body = client.get("/metrics").text
    assert "app_database_up 1.0" in body and "http_requests_total" in body
