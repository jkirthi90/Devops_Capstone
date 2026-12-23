# Devops_Capstone: one three-tier app, built up one DevOps layer at a time

A task-list app (Nginx web tier, Flask API, PostgreSQL) that I took from Docker Compose to a GitOps-managed, monitored Kubernetes deployment. Each project adds one layer to the same app, and each one was built and broken on purpose on a fresh KodeKloud Ubuntu VM.

```mermaid
flowchart LR
  dev[git push] --> J[Jenkins: test, SonarQube, build, Trivy, push]
  J -->|image| DH[(Docker Hub)]
  J -->|bumps image tag in k8s/| GH[(GitHub)]
  GH -->|pulls| A[Argo CD]
  A --> K[k3d cluster: web, api, db]
  DH --> K
  K -->|/metrics| P[Prometheus + Grafana + alerts]
```

## In action

| CI pipeline (Jenkins) | GitOps (Argo CD) |
|---|---|
| ![Jenkins pipeline: 9 green stages](docs/images/jenkins-pipeline.png) | ![Argo CD: 3 apps Healthy and Synced](docs/images/argocd-apps.png) |

![Grafana RED dashboard: request rate, error ratio, p95 latency](docs/images/grafana-red.png)

## Projects

| # | Project | What it adds | Key tools | Details |
|---|---|---|---|---|
| 1 | Containerise the app | Three tiers on two Docker networks; only the API can reach the database | Docker, Compose, Nginx, Flask, PostgreSQL | [docs/project-1-compose.md](docs/project-1-compose.md) |
| 2 | Continuous integration | Every push tests the API and pushes a uniquely tagged image | Jenkins, pytest, Docker Hub | [docs/project-2-jenkins-ci.md](docs/project-2-jenkins-ci.md) |
| 3 | Kubernetes | StatefulSet, Deployments, probes, limits, NetworkPolicy | Kubernetes, kubectl | [docs/project-3-kubernetes.md](docs/project-3-kubernetes.md) |
| 4 | Infrastructure as code | Blank VM to running app with one command | Ansible, Terraform, k3d | [docs/project-4-ansible-terraform.md](docs/project-4-ansible-terraform.md) |
| 5 | GitOps and security gates | Git is the source of truth; code and image are scanned before deploy | Argo CD, SonarQube, Trivy, pytest-cov | [docs/project-5-gitops-security.md](docs/project-5-gitops-security.md) |
| 6 | Monitoring and alerting | RED dashboard and 5 alerts, each tested by breaking the system | Prometheus, Grafana, PromQL | [docs/project-6-monitoring.md](docs/project-6-monitoring.md) |
| 7 | Multi-node cluster on AWS | kubeadm control plane and worker on EC2 | AWS, kubeadm | Planned |

Projects 4 to 6 are tagged in Git (`project-4`, `project-5`, `project-6`), so any stage can be checked out.

## Run it

On a blank Ubuntu 24.04 VM (2 vCPU, 8 GB RAM for Projects 5 and 6):

```bash
git clone https://github.com/jkirthi90/Devops_Capstone.git && cd Devops_Capstone
bash scripts/bootstrap.sh
```

`bootstrap.sh` runs Ansible (packages, Docker, Jenkins, SonarQube, kubectl, k3d, Terraform), then `up.sh` creates the cluster with Terraform, installs Argo CD, and lets Argo CD deploy the app and the monitoring stack. The app is on port 30080, and the monitoring stack settles a few minutes later.

Ansible adds you to the `docker` group, but a terminal that was already open keeps its old groups. If `docker` or `k3d` then says `permission denied while trying to connect to the docker API at unix:///var/run/docker.sock`, run `newgrp docker` (or log out and back in). Don't use `sudo`: the kubeconfig and Terraform state would end up owned by root.

Jenkins and SonarQube need a one-time setup in their UIs (credentials, SonarQube token and webhook, quality gate, pipeline job). The steps are in [Project 5](docs/project-5-gitops-security.md#first-time-ci-setup).

## Repo layout

```text
api/          Flask API, Dockerfile, tests
web/          index.html and nginx.conf
db/           init.sql
k8s/          Kubernetes manifests (synced by Argo CD)
argocd/       Argo CD Applications: app, monitoring stack, monitoring extras
monitoring/   ServiceMonitor, Grafana dashboard, alert rules
ansible/      machine setup (site.yml, ci.yml)
terraform/    cluster/ (k3d) and app/ (namespace, Secret, ConfigMaps)
ci/jenkins/   Jenkins image with Python and the Docker CLI
scripts/      bootstrap.sh and up.sh
Jenkinsfile   CI pipeline
```

## Practices followed

- **No secrets in Git:** `.env`, `terraform.tfvars` and `*.tfstate` are ignored; tokens live in Jenkins credentials.
- **Pinned versions:** Trivy 0.77.0, Helm chart 96.7.0; no `latest` for tools.
- **Every change goes through Git:** fixes are reverted with `git revert`, not by editing the cluster.
- **Failure testing:** each project ends with "break-it" challenges, and the fixes they led to are documented in the project files.
