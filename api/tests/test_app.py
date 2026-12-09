from unittest.mock import MagicMock, patch

import psycopg
import pytest

from app import app


@pytest.fixture
def client():
    app.config.update(TESTING=True)
    return app.test_client()


def fake_conn(rows=None, row=None):
    """A stand-in for psycopg.connect() that returns canned rows."""
    conn = MagicMock()
    conn.__enter__.return_value = conn
    cursor = conn.execute.return_value
    cursor.fetchall.return_value = rows or []
    cursor.fetchone.return_value = row
    return conn


def test_list_tasks(client):
    with patch("app.psycopg.connect", return_value=fake_conn(rows=[(1, "Learn", False)])):
        resp = client.get("/api/tasks")
    assert resp.status_code == 200
    assert resp.get_json() == [{"id": 1, "title": "Learn", "done": False}]


def test_add_task(client):
    with patch("app.psycopg.connect", return_value=fake_conn(row=(2, "Ship", False))):
        resp = client.post("/api/tasks", json={"title": "Ship"})
    assert resp.status_code == 201
    assert resp.get_json()["title"] == "Ship"


def test_add_task_rejects_empty_title(client):
    resp = client.post("/api/tasks", json={"title": "   "})
    assert resp.status_code == 400


def test_health_reports_db_down(client):
    with patch("app.psycopg.connect", side_effect=psycopg.OperationalError("down")):
        resp = client.get("/api/health")
    assert resp.status_code == 503
    assert resp.get_json()["db"] == "down"
