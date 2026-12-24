#!/usr/bin/env bash
# Prepares an Ubuntu 24.04 node for kubeadm. Run on every node, as root.
set -euo pipefail
K8S_MINOR=v1.35

# 1. kubelet refuses to start while swap is on
swapoff -a

# 2. kernel modules: overlayfs for container images, and bridged pod traffic visible to iptables
cat > /etc/modules-load.d/k8s.conf <<MODS
overlay
br_netfilter
MODS
modprobe overlay && modprobe br_netfilter
cat > /etc/sysctl.d/k8s.conf <<SYS
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
SYS
sysctl --system >/dev/null

# 3. container runtime: containerd, using the same cgroup driver as kubelet (systemd)
apt-get update -q && apt-get install -yq containerd
mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd

# 4. kubeadm, kubelet, kubectl from the official Kubernetes repo, pinned so apt upgrade can't move them
apt-get install -yq apt-transport-https ca-certificates curl gpg
curl -fsSL https://pkgs.k8s.io/core:/stable:/$K8S_MINOR/deb/Release.key | gpg --dearmor -o /etc/apt/keyrings/kubernetes.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes.gpg] https://pkgs.k8s.io/core:/stable:/$K8S_MINOR/deb/ /" > /etc/apt/sources.list.d/kubernetes.list
apt-get update -q && apt-get install -yq kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl
echo "node ready for kubeadm"
