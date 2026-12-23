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
kubectl apply -f argocd/

# The Prometheus operator checks for its CRDs only once, at startup. If Argo CD
# starts the operator before the CRDs are ready, Prometheus is never created.
# Wait for the CRD and the operator, then restart the operator once (harmless if it was fine).
timeout 600 bash -c 'until kubectl get crd prometheuses.monitoring.coreos.com >/dev/null 2>&1; do sleep 5; done'
kubectl wait --for=condition=Established crd/prometheuses.monitoring.coreos.com --timeout=120s
timeout 600 bash -c 'until kubectl -n monitoring get deploy/kube-prometheus-stack-operator >/dev/null 2>&1; do sleep 5; done'
kubectl -n monitoring rollout restart deploy/kube-prometheus-stack-operator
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
