# Project 2: continuous integration with Jenkins

## Purpose

Make every push to `main` prove the API still works, then publish an image that can be traced back to the exact commit.

## What I built

- Unit tests for the API with pytest that run without a database, so CI needs no extra services.
- A Jenkins image (`ci/jenkins/Dockerfile`) with Python and the Docker CLI, talking to the host's Docker through the mounted socket.
- A declarative `Jenkinsfile`: Test → Build → Push.
- Images tagged `kirthij90/three-tier-api:<build>-<sha>`, so every image points to one build and one commit.

```mermaid
flowchart LR
  push[push to main] --> T[Test: pytest] --> B[Build image] --> P[Push to Docker Hub]
```

## Procedure

1. Added `api/tests/` and `api/requirements-dev.txt`; ran the tests in a throwaway `python:3.12-slim` container.
2. Added `api/.dockerignore` so tests and virtual environments stay out of the image.
3. Built and ran Jenkins on port 8082 with a `jenkins_home` volume and the Docker socket.
4. Stored the Docker Hub access token as the Jenkins credential `dockerhub` (never in the repo).
5. Created a Pipeline job on branch `*/main` that reads the `Jenkinsfile` from the repo.
6. Pulled a CI-built image into Compose with `TAG=<build>-<sha> docker compose up -d api`.

## Problems I solved

| Symptom | Cause | Fix |
|---|---|---|
| Port 8080 already in use | a preinstalled Jenkins on the sandbox | mapped Jenkins to 8082 |
| `couldn't find remote ref refs/heads/master` | the branch is `main` | Branch Specifier `*/main` |

## What I learned

- A unique tag per build makes rollbacks and audits possible; `latest` can't tell you what is running.
- Credentials belong in the CI tool's store, injected at run time.
