#!/usr/bin/env bash
# Saves and checks an etcd snapshot on a kubeadm control plane node.
# Usage: sudo ./etcd-backup.sh [FILE]
# Docs: https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/
set -euo pipefail

file="${1:-/opt/etcd-backup-$(date +%Y%m%d-%H%M%S).db}"
pki=/etc/kubernetes/pki/etcd

for tool in etcdctl etcdutl; do
  command -v "$tool" >/dev/null || { echo "$tool is not installed" >&2; exit 1; }
done
[ ! -e "$file" ] || { echo "$file already exists" >&2; exit 1; }

# The snapshot holds every Secret in the cluster, so only root may read it.
umask 077

ETCDCTL_API=3 etcdctl snapshot save "$file" \
  --endpoints=https://127.0.0.1:2379 \
  --cacert="$pki/ca.crt" \
  --cert="$pki/server.crt" \
  --key="$pki/server.key"

etcdutl snapshot status "$file" --write-out=table
