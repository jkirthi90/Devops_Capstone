#!/usr/bin/env bash
# Builds the kubeadm cluster on the 2 EC2 nodes from terraform/aws, then deploys the app.
# Run from the repo root on the workstation, after: terraform -chdir=terraform/aws apply
set -euo pipefail
TF=terraform/aws
KCFG=~/.kube/aws-config
ip() { terraform -chdir=$TF output -json "$1" | python3 -c "import json,sys; print(json.load(sys.stdin)['$2'])"; }
CP=$(ip public_ips cp); WORKER=$(ip public_ips worker); CP_PRIV=$(ip private_ips cp)
echo "CP=$CP WORKER=$WORKER"
SSH="ssh -i $HOME/.ssh/k8s -o StrictHostKeyChecking=accept-new"
SCP="scp -i $HOME/.ssh/k8s -o StrictHostKeyChecking=accept-new"

echo "== 1. prepare both nodes"
for n in $CP $WORKER; do
  $SCP scripts/k8s/node-setup.sh ubuntu@$n:
  $SSH ubuntu@$n 'sudo bash node-setup.sh'
done

echo "== 2. control plane (skipped if already initialised)"
$SSH ubuntu@$CP "test -f /etc/kubernetes/admin.conf || sudo kubeadm init --pod-network-cidr=10.244.0.0/16 --apiserver-cert-extra-sans=$CP"

echo "== 3. kubeconfig for this workstation"
$SSH ubuntu@$CP 'sudo cat /etc/kubernetes/admin.conf' > $KCFG
chmod 600 $KCFG
sed -i "s|https://$CP_PRIV:6443|https://$CP:6443|" $KCFG
export KUBECONFIG=$KCFG

echo "== 4. network plugin (pinned)"
kubectl apply -f https://github.com/flannel-io/flannel/releases/download/v0.28.9/kube-flannel.yml

echo "== 5. join the worker (skipped if already joined); the token never prints"
if ! $SSH ubuntu@$WORKER 'test -f /etc/kubernetes/kubelet.conf'; then
  JOIN=$($SSH ubuntu@$CP 'sudo kubeadm token create --print-join-command')
  $SSH ubuntu@$WORKER "sudo $JOIN" >/dev/null
  unset JOIN
fi
kubectl wait --for=condition=Ready node --all --timeout=300s

echo "== 6. storage: local-path as the default StorageClass (pinned)"
kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.37/deploy/local-path-storage.yaml
kubectl patch storageclass local-path -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'

echo "== 7. namespace, Secret, ConfigMaps: terraform/app in its own 'aws' workspace"
terraform -chdir=terraform/app workspace select -or-create aws
terraform -chdir=terraform/app apply -auto-approve -var kubeconfig=$KCFG
terraform -chdir=terraform/app workspace select default     # back, so up.sh keeps targeting k3d

echo "== 8. Argo CD and the app"
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl -n argocd rollout status deploy/argocd-server --timeout=300s
kubectl apply -f argocd/three-tier-app.yaml
echo "Done. App: http://$CP:30080  (kubectl: export KUBECONFIG=$KCFG)"
