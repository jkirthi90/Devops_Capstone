## three-tier-app##

A task-list app split into three tiers, each in its own container:

- **web**: Nginx serves the page and proxies `/api/` to the API. It's the only tier with a public port (8080).
- **api**: Flask + gunicorn REST API on port 5000. It sits on both Docker networks.
- **db**: PostgreSQL 16 with a named volume. Only the API can reach it.

## Run

```bash
cp .env.example .env        # change the password
docker compose up -d --build
curl -s localhost:8080/api/health
```

## Endpoints

| Method | Path | Does |
|---|---|---|
| GET | /api/health | API + database status |
| GET | /api/tasks | List tasks |
| POST | /api/tasks | Add a task: `{"title": "..."}` |

## Stop

`docker compose down` keeps the data. `docker compose down -v` deletes it.

## CI (Project 2)

Jenkins tests the API, builds `api`, and pushes `<DOCKERHUB_USER>/three-tier-api:<build>-<sha>` and `:latest` to Docker Hub.

```bash
# run the unit tests (no database needed)
docker run --rm -v "$PWD/api":/app -w /app python:3.12-slim \
  sh -c "pip install -q -r requirements-dev.txt && pytest -q"

# Jenkins on the KodeBox (port 8081)
docker build -t my-jenkins ci/jenkins
docker run -d --name jenkins --restart unless-stopped -p 8081:8080 \
  -v jenkins_home:/var/jenkins_home -v /var/run/docker.sock:/var/run/docker.sock \
  --group-add "$(getent group docker | cut -d: -f3)" my-jenkins

# run a CI-built image
docker compose pull api && TAG=<build>-<sha> docker compose up -d api
```
