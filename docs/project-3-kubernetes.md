# Project 3: run the app on Kubernetes

## Purpose

Move the three tiers from Compose to Kubernetes, so the platform restarts, scales and isolates them.

## What I built (`k8s/`)

| Object | Why |
|---|---|
| Namespace `three-tier` | keeps the app's objects together |
| PostgreSQL StatefulSet + PersistentVolumeClaim | stable identity and storage that survives pod restarts |
| API Deployment (2 replicas) | readiness and liveness probes on `/api/health`, CPU and memory requests and limits |
| Web Deployment + NodePort Service on 30080 | the only entry point from outside the cluster |
| Secret and ConfigMaps | database password, `init.sql` and `nginx.conf` kept out of the images |
| NetworkPolicy | only pods labelled `tier: api` may reach the database |

## Procedure

1. Wrote each manifest, labelling pods by tier (`tier: web`, `tier: api`, `tier: db`).
2. Applied them with `kubectl apply -f k8s/` and waited with `kubectl rollout status`.
3. Tested the app through the NodePort, and checked the NetworkPolicy blocks database access from pods that aren't `tier: api`.

## Problems I solved

| Symptom | Cause | Fix |
|---|---|---|
| `ImagePullBackOff`, "repository does not exist" | wrong Docker Hub user, or a private repo | corrected the user; made the repo public |
| NetworkPolicy "not working" | the policy was never applied (missing `kind` line) | every manifest needs `apiVersion`, `kind`, `metadata`, `spec`; checked with `kubectl get networkpolicy` |
| `nslookup kubernetes.default`: NXDOMAIN | busybox handles short names badly; DNS was fine | used the full name `kubernetes.default.svc.cluster.local` |

## What I learned

- Readiness decides whether a pod gets traffic; liveness decides whether it is restarted.
- A StatefulSet, not a Deployment, for anything that owns data.
- Debug from the outside in: `get`, then `describe` and events, then logs.
