import time
from prometheus_flask_exporter import PrometheusMetrics
import os

import psycopg
from flask import Flask, jsonify, request

DATABASE_URL = os.environ["DATABASE_URL"]
app = Flask(__name__)
metrics = PrometheusMetrics(app)


def row_to_dict(row):
    return {"id": row[0], "title": row[1], "done": row[2]}


@app.get("/api/health")
def health():
    try:
        with psycopg.connect(DATABASE_URL, connect_timeout=3) as conn:
            conn.execute("SELECT 1")
        return jsonify(status="ok", db="up")
    except psycopg.OperationalError:
        return jsonify(status="degraded", db="down"), 503


@app.get("/api/tasks")
def list_tasks():
    time.sleep(0.3)
    with psycopg.connect(DATABASE_URL) as conn:
        rows = conn.execute("SELECT id, title, done FROM tasks ORDER BY id").fetchall()
    return jsonify([row_to_dict(r) for r in rows])


@app.post("/api/tasks")
def add_task():
    title = ((request.get_json(silent=True) or {}).get("title") or "").strip()
    if not title:
        return jsonify(error="title is required"), 400
    with psycopg.connect(DATABASE_URL) as conn:
        row = conn.execute(
            "INSERT INTO tasks (title) VALUES (%s) RETURNING id, title, done", (title,)
        ).fetchone()
    return jsonify(row_to_dict(row)), 201
