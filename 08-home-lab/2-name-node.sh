#!/usr/bin/env bash
# Step 6: gives a VM its own name and address, then restarts it.
# Usage: sudo ./2-name-node.sh control | worker1 | worker2
set -euo pipefail

name="${1:-}"
case "$name" in
  control) address=10.10.10.11 ;;
  worker1) address=10.10.10.12 ;;
  worker2) address=10.10.10.13 ;;
  *) echo "Usage: sudo $0 control | worker1 | worker2" >&2; exit 2 ;;
esac

[ "$(id -u)" -eq 0 ] || { echo "Run this with sudo" >&2; exit 1; }
[ ! -e /etc/kubernetes/kubelet.conf ] || {
  echo "This VM is already in a cluster. Run 'sudo kubeadm reset -f' first." >&2
  exit 1
}

# Use the network card and gateway that the VM is using now.
read -r gateway card < <(ip -4 route show default | awk '{print $3, $5; exit}') || true
case "${gateway:-}" in
  10.10.10.*) ;;
  *) echo "This VM isn't on the k8s-net network. Check Settings > Network in VirtualBox." >&2; exit 1 ;;
esac
connection=$(nmcli -g GENERAL.CONNECTION device show "$card")

hostnamectl set-hostname "$name"
nmcli connection modify "$connection" ipv4.method manual \
  ipv4.addresses "$address/24" ipv4.gateway "$gateway" ipv4.dns "1.1.1.1 8.8.8.8"

# Copies of a VM share one machine ID, so make a new one.
rm -f /etc/machine-id
systemd-machine-id-setup

echo "This VM is now $name ($address). Restarting..."
systemctl reboot
