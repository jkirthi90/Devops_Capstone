# Project 5: GitOps with Argo CD and security gates in CI

## Purpose

Make Git the only way to change what runs, and stop vulnerable or untested code before it reaches the cluster.

## What I built

```mermaid
flowchart LR
  push[push] --> T[Test + coverage] --> S[SonarQube scan] --> Q{Quality gate}
  Q -->|pass| B[Build] --> V{Trivy: CRITICAL CVEs?}
  V -->|none| P[Push image] --> U[Commit new tag to k8s/api.yaml]
  U --> G[(GitHub)] --> A[Argo CD syncs the cluster]
```

- **Argo CD** Application on `k8s/` with automated sync, `prune` and `selfHeal`: manual changes to the cluster are reverted.
- **Jenkins pipeline:** pytest with coverage → SonarQube scan → quality gate (via webhook) → build → Trivy 0.77.0 (fails on CRITICAL) → push → "bump manifest" commit by `jenkins-ci`, which Argo CD then deploys.
- **SonarQube quality gate:** Reliability A, Security A, coverage at least 80% (current: 92%).
- **Ansible `ci.yml`:** runs Jenkins and SonarQube as containers on a `ci` network, with the kernel settings SonarQube needs.

![Jenkins pipeline: all stages green in under 2 minutes](images/jenkins-pipeline.png)

![Argo CD tree: every object of the app, Healthy and Synced](images/argocd-tree.png)

## Procedure

1. Installed Argo CD from `up.sh` and pointed an Application at the repo.
2. Added SonarQube and the quality gate, with tokens in Jenkins credentials (`sonar-token`, `github`, `dockerhub`).
3. Added the Trivy stage with a pinned version (Trivy 0.69.4 to 0.69.6 and `latest` were compromised in March 2026).
4. Added the bump stage; the job ignores commits by `jenkins-ci` to avoid a build loop.

## Break-it tests

| Broke | Result |
|---|---|
| Removed the coverage report | gate failed on coverage, build stopped |
| Added `Django==2.2.0` | SonarQube passed, Trivy found CRITICAL CVEs; the image was built but never pushed |
| `kubectl delete deploy/web` | Argo CD self-heal recreated it within seconds |

## Problems I solved

- SonarQube rejected the Jenkins webhook URL (private address): allowed the `ci` subnet.
- The gate first failed on a CSRF hotspot (rule S4502); reviewed it (the API has no cookies or sessions) and documented the exception in `sonar-project.properties`.
- `git push` rejected after Jenkins's bump commit: `git pull --rebase` before every push.

## What I learned

- Pull-based deploys: CI never touches the cluster; Argo CD watches Git.
- SonarQube checks code (SAST); Trivy checks the built image, including OS packages. Both are needed.
