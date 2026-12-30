#!/usr/bin/env bash
# Step 4: gets a Rocky Linux 9 VM ready for Kubernetes.
# Usage: sudo ./1-prepare.sh
# Docs: https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/
set -euo pipefail

version=v1.37

[ "$(id -u)" -eq 0 ] || { echo "Run this with sudo" >&2; exit 1; }
. /etc/os-release
[ "$ID" = rocky ] && [ "${VERSION_ID%%.*}" = 9 ] || { echo "This script is for Rocky Linux 9" >&2; exit 1; }

echo "== Turning off swap, which the kubelet doesn't accept by default"
swapoff -a
sed -i '/^[^#].*\sswap\s/s/^/#/' /etc/fstab

echo "== Relaxing SELinux and turning off the firewall (lab only)"
setenforce 0 || true
sed -i 's/^SELINUX=enforcing$/SELINUX=permissive/' /etc/selinux/config
systemctl disable --now firewalld 2>/dev/null || true

echo "== Letting Linux pass traffic between pods"
printf 'overlay\nbr_netfilter\n' > /etc/modules-load.d/k8s.conf
modprobe overlay
modprobe br_netfilter
cat > /etc/sysctl.d/k8s.conf <<'EOF'
net.ipv4.ip_forward = 1
net.bridge.bridge-nf-call-iptables = 1
net.bridge.bridge-nf-call-ip6tables = 1
EOF
sysctl --system >/dev/null

# NetworkManager must leave the pod network's own interfaces alone.
cat > /etc/NetworkManager/conf.d/calico.conf <<'EOF'
[keyfile]
unmanaged-devices=interface-name:cali*;interface-name:tunl*;interface-name:vxlan.calico
EOF

echo "== Installing containerd, which runs the containers"
dnf install -y curl tar iproute-tc
curl -fsSL https://download.docker.com/linux/centos/docker-ce.repo -o /etc/yum.repos.d/docker-ce.repo
dnf install -y containerd.io
mkdir -p /etc/containerd
containerd config default | sed 's/SystemdCgroup = false/SystemdCgroup = true/' > /etc/containerd/config.toml
grep -q 'SystemdCgroup = true' /etc/containerd/config.toml || {
  echo "Couldn't set SystemdCgroup in /etc/containerd/config.toml" >&2
  exit 1
}
systemctl enable containerd
systemctl restart containerd

echo "== Installing the Kubernetes tools"
cat > /etc/yum.repos.d/kubernetes.repo <<EOF
[kubernetes]
name=Kubernetes
baseurl=https://pkgs.k8s.io/core:/stable:/$version/rpm/
enabled=1
gpgcheck=1
gpgkey=https://pkgs.k8s.io/core:/stable:/$version/rpm/repodata/repomd.xml.key
exclude=kubelet kubeadm kubectl cri-tools kubernetes-cni
EOF
dnf install -y kubelet kubeadm kubectl --disableexcludes=kubernetes
systemctl enable kubelet
echo 'runtime-endpoint: unix:///run/containerd/containerd.sock' > /etc/crictl.yaml

echo "== Adding the names of the three VMs"
if ! grep -q '10.10.10.11' /etc/hosts; then
  cat >> /etc/hosts <<'EOF'
10.10.10.11 control
10.10.10.12 worker1
10.10.10.13 worker2
EOF
fi

echo
echo "Done. Next: sudo poweroff, then clone this VM (step 5)."
