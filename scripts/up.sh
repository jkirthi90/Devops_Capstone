#!/usr/bin/env bash
# Brings up the whole stack after bootstrap.sh: cluster, K8s pieces, app, health check.
set -euo pipefail
cd "$(dirname "$0")/.."

echo ">> 1/4 Cluster (k3d)"
terraform -chdir=terraform/cluster init -input=false && terraform -chdir=terraform/cluster apply -auto-approve

echo ">> 2/4 Namespace, Secret, ConfigMaps"
terraform -chdir=terraform/app init -input=false && terraform -chdir=terraform/app apply -auto-approve

echo ">> 3/4 Workloads"
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd --server-side --force-conflicts \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl -n argocd rollout status deploy/argocd-server --timeout=300s
kubectl apply -f argocd/three-tier-app.yaml
timeout 300 bash -c 'until kubectl -n three-tier get deploy/api >/dev/null 2>&1; do sleep 5; done'

echo ">> 4/4 Waiting for the app"
kubectl -n three-tier rollout status statefulset/db --timeout=180s
kubectl -n three-tier rollout status deployment/api --timeout=180s
kubectl -n three-tier rollout status deployment/web --timeout=180s

# Retry the health check for up to 2 minutes (24 tries x 5 seconds)
for i in $(seq 1 24); do
  if curl -fs localhost:30080/api/health | grep -q '"db":"up"'; then
    echo "Healthy: $(curl -s localhost:30080/api/health)"
    break
  fi
  if [ "$i" -eq 24 ]; then
    echo "ERROR: app not healthy after 2 minutes" >&2
    exit 1
  fi
  sleep 5
done

echo ">> Done: http://localhost:30080"
