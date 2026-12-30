#!/usr/bin/env bash
# Step 7: adds storage and 'kubectl top'. Run it on control after the workers join.
# Usage: ./4-add-ons.sh
set -euo pipefail

local_path=v0.0.39

kc() { kubectl --context home-lab "$@"; }

workers=$(kc get nodes -l '!node-role.kubernetes.io/control-plane' -o name | wc -l)
[ "$workers" -ge 1 ] || { echo "No workers yet. Run the 'kubeadm join' line on them first." >&2; exit 1; }

echo "== Waiting for the nodes to be ready"
kc wait --for=condition=Ready nodes --all --timeout=300s

echo "== Adding storage, so apps can ask for a disk"
kc apply -f "https://raw.githubusercontent.com/rancher/local-path-provisioner/$local_path/deploy/local-path-storage.yaml"
kc annotate storageclass local-path storageclass.kubernetes.io/is-default-class=true --overwrite

echo "== Adding metrics-server, so 'kubectl top' works"
kc apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
# The lab's certificates are self-signed, so tell metrics-server to accept them. Lab only.
args=$(kc get deployment metrics-server -n kube-system -o jsonpath='{.spec.template.spec.containers[0].args}')
if [[ "$args" != *--kubelet-insecure-tls* ]]; then
  kc patch deployment metrics-server -n kube-system --type=json \
    -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
fi
kc rollout status deployment/metrics-server -n kube-system --timeout=300s

echo
kc get nodes
