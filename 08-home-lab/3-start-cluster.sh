#!/usr/bin/env bash
# Step 7: starts Kubernetes on the control VM.
# Usage: ./3-start-cluster.sh   (without sudo, it asks when it needs it)
set -euo pipefail

calico=v3.33.1

[ "$(id -u)" -ne 0 ] || { echo "Run this as your normal user, without sudo" >&2; exit 1; }
[ "$(hostname -s)" = control ] || { echo "Run this on the control VM" >&2; exit 1; }
[ ! -e "$HOME/.kube/config" ] || { echo "$HOME/.kube/config already exists. Is the cluster already running?" >&2; exit 1; }

echo "== Starting Kubernetes (this takes a few minutes)"
sudo kubeadm init --pod-network-cidr=10.244.0.0/16 --kubernetes-version="$(kubeadm version -o short)"

echo "== Letting your user run kubectl"
mkdir -p "$HOME/.kube"
sudo cp /etc/kubernetes/admin.conf "$HOME/.kube/config"
sudo chown "$(id -u):$(id -g)" "$HOME/.kube/config"
kubectl config rename-context kubernetes-admin@kubernetes home-lab

if ! grep -q 'alias k=kubectl' "$HOME/.bashrc"; then
  echo 'alias k=kubectl' >> "$HOME/.bashrc"
fi

echo "== Adding the pod network"
kubectl apply -f "https://raw.githubusercontent.com/projectcalico/calico/$calico/manifests/calico.yaml"

echo
echo "Run this line on worker1 and worker2:"
echo
echo "sudo $(sudo kubeadm token create --print-join-command)"
echo
echo "Then come back here and run ./4-add-ons.sh"
