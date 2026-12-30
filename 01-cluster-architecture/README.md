# 01: Cluster architecture, installation and configuration (25%)

## Control plane in one minute

| Component | Job | If it's down |
|---|---|---|
| kube-apiserver | Front door for every request | `kubectl` stops working |
| etcd | Stores all cluster state | The API server fails |
| kube-scheduler | Picks a node for each pod | New pods stay Pending |
| kube-controller-manager | Keeps actual state matching desired state | ReplicaSets don't replace pods |
| kubelet (every node) | Runs pods on its node | Node becomes NotReady |

kubeadm runs the first four as static pods from `/etc/kubernetes/manifests`.

## RBAC

- **Role + RoleBinding:** permissions in one namespace.
- **ClusterRole + ClusterRoleBinding:** permissions in the whole cluster.
- **ClusterRole + RoleBinding:** reusable rules, limited to one namespace.

```bash
k create role pod-reader --verb=get,list,watch --resource=pods -n dev
k create rolebinding read-pods --role=pod-reader --serviceaccount=dev:app -n dev
k auth can-i list pods --as=system:serviceaccount:dev:app -n dev
```

YAML: [rbac.yaml](rbac.yaml)

## Create a cluster with kubeadm

```bash
sudo kubeadm init --pod-network-cidr=10.244.0.0/16
# Copy admin.conf as the output explains, then install a CNI plugin.
kubeadm token create --print-join-command   # run the printed command on each worker
```

Nodes stay NotReady until a CNI plugin is installed. The pod CIDR must match the plugin's configuration.

For a highly available control plane, put a load balancer in front of the API servers and use `--control-plane-endpoint` with `--upload-certs`.

## Upgrade a cluster

The commands below are for Ubuntu and Debian. On Rocky Linux, use `dnf` with `--disableexcludes=kubernetes` instead of `apt-get`, and skip the `apt-mark` lines.

Upgrade one minor version at a time, control plane first. First point the package repository at the target minor version.

```bash
# First control plane node
sudo apt-mark unhold kubeadm && sudo apt-get update
sudo apt-get install -y kubeadm='<VERSION>' && sudo apt-mark hold kubeadm
sudo kubeadm upgrade plan
sudo kubeadm upgrade apply v<VERSION>

k drain <NODE> --ignore-daemonsets
sudo apt-mark unhold kubelet kubectl
sudo apt-get install -y kubelet='<VERSION>' kubectl='<VERSION>'
sudo apt-mark hold kubelet kubectl
sudo systemctl daemon-reload && sudo systemctl restart kubelet
k uncordon <NODE>
```

On other nodes, use `sudo kubeadm upgrade node` instead of `upgrade apply`.

## etcd backup and restore

```bash
sudo ETCDCTL_API=3 etcdctl snapshot save /opt/etcd-backup.db \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key

sudo etcdutl snapshot status /opt/etcd-backup.db -w table
sudo etcdutl snapshot restore /opt/etcd-backup.db --data-dir=/var/lib/etcd-restored
```

After a restore, change the etcd data `hostPath` in `/etc/kubernetes/manifests/etcd.yaml` to the new directory and wait for the pod to restart. Older etcd versions use `etcdctl snapshot restore`.

## Helm and Kustomize

```bash
helm repo add <NAME> <URL> && helm repo update
helm install <RELEASE> <NAME>/<CHART> -n <NAMESPACE> --create-namespace
helm upgrade <RELEASE> <NAME>/<CHART> -n <NAMESPACE> --set key=value
helm rollback <RELEASE> 1 -n <NAMESPACE>
helm template <RELEASE> <NAME>/<CHART>      # show the YAML without installing

k kustomize <DIRECTORY>                     # show the result
k apply -k <DIRECTORY>
```

## CRDs, operators and extension interfaces

- **CRD:** adds a new resource type to the API. **Operator:** a controller that acts on it.
- **CNI:** pod networking. **CSI:** storage. **CRI:** container runtime.

```bash
k get crds
k api-resources --api-group=<GROUP>
k explain <RESOURCE>.spec
```

## The flow in one view

The same steps as plain text, so you can copy them into your own notes.

```text
================================================================================
                        KUBEADM UPGRADE AND ETCD RESTORE
================================================================================

[ 1. UPGRADE THE CONTROL PLANE ]
================================
Purpose: Go up one minor version at a time.

  CHOOSE THE NEXT MINOR VERSION
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. Prepare                                                                   │
│    - Save an etcd snapshot.                                                  │
│    - Point the package repository at the new minor version.                  │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. Upgrade kubeadm                                                           │
│    - Install the new kubeadm package.                                        │
│    - sudo kubeadm upgrade plan                                               │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. Upgrade the Control Plane                                                 │
│      First control plane node  : sudo kubeadm upgrade apply v<VERSION>       │
│      Other control plane nodes : sudo kubeadm upgrade node                   │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 4. Upgrade the kubelet on That Node                                          │
│    - k drain <NODE> --ignore-daemonsets                                      │
│    - Install the new kubelet and kubectl, then restart the kubelet.          │
│    - k uncordon <NODE>                                                       │
└──────────────────────────────────────────────────────────────────────────────┘


[ 2. UPGRADE THE WORKERS ]
==========================
Purpose: Do one worker at a time.

  THE CONTROL PLANE IS DONE
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. Upgrade kubeadm on the Worker                                             │
│    - Install the new kubeadm package.                                        │
│    - sudo kubeadm upgrade node                                               │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. Drain, Upgrade, Uncordon                                                  │
│    - Drain it from the control plane node.                                   │
│    - Install the new kubelet, and restart it.                                │
│    - Uncordon it. Forgetting this is a common mistake.                       │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. Check                                                                     │
│    - k get nodes                                                             │
│    - Every node is Ready, with the new version.                              │
└──────────────────────────────────────────────────────────────────────────────┘


[ 3. RESTORE ETCD ]
===================
Purpose: Bring back the state from a snapshot.

  YOU HAVE A SNAPSHOT
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. Check the Snapshot                                                        │
│    - sudo etcdutl snapshot status /opt/etcd-backup.db -w table               │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. Restore into a New Folder                                                 │
│    - sudo etcdutl snapshot restore, with --data-dir=/var/lib/etcd-restored   │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. Point etcd at the New Folder                                              │
│    - Change the hostPath in /etc/kubernetes/manifests/etcd.yaml              │
│    - The etcd pod restarts by itself.                                        │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 4. Check                                                                     │
│    - Anything created after the snapshot is gone.                            │
└──────────────────────────────────────────────────────────────────────────────┘

================================================================================
```

## Common mistakes

- Forgetting `-n` when creating a RoleBinding.
- Writing a service account as `app` instead of `<NAMESPACE>:app`.
- Leaving a node cordoned after an upgrade.
- Editing a static pod with `kubectl edit`. Change the file on the node instead.

## Practice

**Task 1.** In namespace `dev`, let service account `app` list and create Deployments but not delete them. Prove it.

<details><summary>Answer</summary>

```bash
k create ns dev
k create sa app -n dev
k create role deployer --verb=list,create --resource=deployments.apps -n dev
k create rolebinding deployer --role=deployer --serviceaccount=dev:app -n dev
k auth can-i create deployments --as=system:serviceaccount:dev:app -n dev   # yes
k auth can-i delete deployments --as=system:serviceaccount:dev:app -n dev   # no
```
</details>

**Task 2.** On a kubeadm practice cluster, save an etcd snapshot, create a ConfigMap, restore the snapshot and explain why the ConfigMap is gone.

<details><summary>Answer</summary>

Use the commands in the etcd section. The ConfigMap was created after the snapshot, so it isn't in the restored data.
</details>

## Practice files

| File | What it shows |
|---|---|
| [rbac.yaml](rbac.yaml) | Role and RoleBinding in one namespace |
| [clusterrole.yaml](clusterrole.yaml) | ClusterRole used cluster-wide and in one namespace |
| [kubeadm-config.yaml](kubeadm-config.yaml) | kubeadm settings, including a highly available endpoint |
| [crd.yaml](crd.yaml) | A new resource type with validation |
| [custom-resource.yaml](custom-resource.yaml) | An object of that new type |
| [kustomize/base/kustomization.yaml](kustomize/base/kustomization.yaml) | Kustomize base |
| [kustomize/overlays/prod/kustomization.yaml](kustomize/overlays/prod/kustomization.yaml) | Production overlay: replicas, image tag and ConfigMap |
| [etcd-backup.sh](etcd-backup.sh) | Save and check an etcd snapshot |

## Official docs

- [RBAC](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)
- [Create a cluster with kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/create-cluster-kubeadm/)
- [Highly available clusters](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/high-availability/)
- [Upgrade a kubeadm cluster](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/)
- [Operate etcd](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/)
- [Kustomize](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/)
- [Custom resource definitions](https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/)
- [Helm](https://helm.sh/docs/)
