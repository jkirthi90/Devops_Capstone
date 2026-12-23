# Project 4: from a blank VM to the running app with Ansible and Terraform

## Purpose

Remove every manual setup step, so a new machine reaches a working app with one command, and the same result every time.

## What I built

| Layer | Tool | Does |
|---|---|---|
| Machine | Ansible (`ansible/site.yml`) | installs packages, Docker, kubectl, k3d, Terraform; adds the user to the docker group; generates `.env` and `terraform.tfvars` with a new database password |
| Cluster | Terraform (`terraform/cluster`) | creates a 2-node k3d cluster (1 server, 1 agent); `triggers_replace` rebuilds it when the name or node count changes |
| App plumbing | Terraform (`terraform/app`) | namespace, Secret, ConfigMaps read from `web/` and `db/` |
| Workloads | `scripts/up.sh` | applies `k8s/`, waits for every rollout, retries the health check for 2 minutes |

```bash
bash scripts/bootstrap.sh     # Ansible, then up.sh in the docker group (sg docker)
```

## Procedure

1. Wrote the Ansible playbook against the `local` inventory group, and checked it is idempotent (second run: `changed=0`).
2. Wrote the cluster module with create and destroy provisioners, then the app module.
3. Tied them together in `up.sh`, and tested from a blank VM, then scaled to 2 agents with a variable.

## Problems I solved

| Symptom | Cause | Fix |
|---|---|---|
| Changing `agents` didn't rebuild the cluster | `triggers_replace` was inside the `input` block | moved it to the resource level |
| "cluster already exists" | the destroy step failed (missing docker group), `\|\| true` hid it, and Terraform skips destroy provisioners on tainted resources | deleted the cluster by hand, re-applied; stopped hiding errors |
| Ansible: `No module named 'debian'` | `deb822_repository` needs `python3-debian` | installed it in the first task |
| Docker permission denied right after Ansible | group membership applies to new sessions only | `sg docker -c` in the script, `newgrp docker` by hand; never `sudo` |

## What I learned

- Ansible configures machines; Terraform owns resources and remembers them in state.
- Secrets are generated on the machine and git-ignored (`.env`, `*.tfvars`, `*.tfstate`).
- Chase the first error: a hidden failure surfaced three steps later as a confusing one.
