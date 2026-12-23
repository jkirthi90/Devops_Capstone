# Project 1: containerise a three-tier app with Docker Compose

## Purpose

Run a web front end, an API and a database as separate containers, so each tier can be built, scaled and secured on its own.

## What I built

| Tier | What | Network |
|---|---|---|
| web | Nginx serves `index.html` and proxies `/api/` to the API | `frontend` (published on port 8081) |
| api | Flask + gunicorn REST API on port 5000; reads `DATABASE_URL` | `frontend` and `backend` |
| db | PostgreSQL 16 with a named volume; `init.sql` creates the `tasks` table | `backend` only |

API endpoints: `GET /api/health` (API and database status), `GET /api/tasks`, `POST /api/tasks` with `{"title": "..."}`.

## Procedure

1. Wrote `db/init.sql` and the Flask API, reading the database address from the environment.
2. Wrote `web/nginx.conf`: static page at `/`, reverse proxy for `/api/`, so the browser only ever talks to one origin.
3. Wrote `docker-compose.yml` with two networks and a database health check; the API starts only when the database is healthy (`depends_on: condition: service_healthy`).
4. Ran and tested it:

```bash
cp .env.example .env              # database credentials
docker compose up -d --build
curl -s localhost:8081/api/health # {"db":"up","status":"ok"}
```

## What I learned

- Containers reach each other by service name (`db`), not `localhost`.
- `docker compose down` keeps the named volume; `down -v` deletes the data.
- `init.sql` runs only on the first start with an empty volume.
- Network separation: the database has no route from the web tier at all.
