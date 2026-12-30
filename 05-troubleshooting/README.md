# 05: Troubleshooting (30%)

The largest domain. Use the same order every time: **get, describe, logs, events**, then go to the node.

```bash
k get pods -A -o wide
k describe pod <POD>
k logs <POD> -c <CONTAINER> --previous
k get events --sort-by=.lastTimestamp
```

## Pod status: what to check

| Status | Usual cause | First check |
|---|---|---|
| Pending | No node fits, a taint, or an unbound PVC | Events in `describe` |
| ImagePullBackOff | Wrong image or tag, or missing registry credentials | Events in `describe` |
| CrashLoopBackOff | App exits, wrong command, or missing config | `logs --previous` |
| CreateContainerConfigError | Missing ConfigMap or Secret | Events in `describe` |
| OOMKilled (exit 137) | Memory limit too low, or a leak | `describe`, Last State |
| Running but not Ready | Readiness probe failing | Events in `describe` |

## Node NotReady

```bash
k describe node <NODE>
# then on the node:
sudo systemctl status kubelet
sudo journalctl -u kubelet --no-pager | tail -50
sudo systemctl status containerd
df -h
sudo systemctl enable --now kubelet      # if it was stopped or disabled
```

## Control plane down

If `kubectl` doesn't work, go to the control plane node:

```bash
sudo crictl ps -a | grep -E 'apiserver|etcd|scheduler|controller'
sudo crictl logs <CONTAINER-ID>
sudo ls /etc/kubernetes/manifests
sudo journalctl -u kubelet --no-pager | tail -50
```

A typo in a static pod manifest is a common cause. Copy the file somewhere **outside** the manifests folder before editing it. The kubelet applies the saved change by itself.

## Service not reachable

Follow the traffic:

1. Is the pod Ready, and does the app answer on the pod IP?
2. Does the Service have endpoints?
3. Is `targetPort` right?
4. Does DNS resolve the name?
5. Is a NetworkPolicy blocking it?
6. Is kube-proxy, or its replacement, running?

## Resource usage

```bash
k top nodes
k top pods -A --sort-by=memory
k top pod <POD> --containers
```

These need metrics-server.

## The flow in one view

The same steps as plain text, so you can copy them into your own notes.

```text
================================================================================
                  TROUBLESHOOTING: GET, DESCRIBE, LOGS, EVENTS
================================================================================

[ 1. A POD HAS A PROBLEM ]
==========================
Purpose: Let the status choose the next step.

  k get pods -A -o wide
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. Read the Status                                                           │
│      Pending                    : describe. No node, a taint, or a PVC       │
│      ImagePullBackOff           : describe. Image name or login              │
│      CreateContainerConfigError : describe. ConfigMap or Secret missing      │
│      CrashLoopBackOff           : logs --previous                            │
│      OOMKilled                  : describe, Last State. Memory limit         │
│      Running, not Ready         : describe. Readiness probe                  │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. Fix the Owner, Not the Pod                                                │
│    - Change the Deployment. A pod that you edit is replaced later.           │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. Test Again                                                                │
│    - There may be a second fault behind the first one.                       │
└──────────────────────────────────────────────────────────────────────────────┘


[ 2. A NODE IS NOTREADY ]
=========================
Purpose: Go to the node and check the kubelet.

  k describe node <NODE>
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. Check the kubelet                                                         │
│    - sudo systemctl status kubelet                                           │
│    - sudo journalctl -u kubelet --no-pager | tail -50                        │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. Check What It Needs                                                       │
│    - sudo systemctl status containerd                                        │
│    - df -h                                                                   │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. Start It                                                                  │
│    - sudo systemctl enable --now kubelet                                     │
└──────────────────────────────────────────────────────────────────────────────┘


[ 3. KUBECTL DOESN'T ANSWER ]
=============================
Purpose: Go to the control plane node.

  THE API SERVER IS DOWN
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. Look at the Containers                                                    │
│    - sudo crictl ps -a                                                       │
│    - sudo crictl logs <CONTAINER-ID>                                         │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. Check the Static Pod Files                                                │
│    - sudo ls /etc/kubernetes/manifests                                       │
│    - Copy the file OUTSIDE this folder before you edit it.                   │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. Save and Wait                                                             │
│    - The kubelet applies the change by itself.                               │
└──────────────────────────────────────────────────────────────────────────────┘

================================================================================
```

## Common mistakes

- Reading the current log instead of `--previous` after a crash.
- Fixing the pod instead of the Deployment that owns it.
- Starting the kubelet but not enabling it, so it fails again after a reboot.
- Not testing again after the fix.

## Practice

**Task 1.** Apply [broken.yaml](broken.yaml). It has **three faults**. Get two Ready pods and a working Service.

<details><summary>Hint</summary>

Check the image, the ConfigMap reference and the Service selector.
</details>

<details><summary>Answer</summary>

1. The image tag doesn't exist: `k set image deployment/shop nginx=nginx:1.27`
2. The ConfigMap is missing: `k create configmap shop-config --from-literal=MODE=practice`
3. The Service selector is wrong: `k set selector service shop app=shop`

Verify:

```bash
k rollout status deployment/shop
k get endpointslices -l kubernetes.io/service-name=shop
k run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://shop
```
</details>

**Task 2.** On a practice VM cluster, run `sudo systemctl disable --now kubelet` on a worker. Watch the node go NotReady, then find and fix it.

<details><summary>Answer</summary>

On the worker, `systemctl status kubelet` shows it stopped and disabled. Run `sudo systemctl enable --now kubelet`, then check with `k get nodes`.
</details>

**Task 3.** Apply [broken-scheduling.yaml](broken-scheduling.yaml). Pod `greedy` stays Pending. Find out why and get it running.

<details><summary>Answer</summary>

`k describe pod greedy` shows `Insufficient cpu`. The pod asks for `500` whole CPUs instead of `500m` (half a CPU). Correct the file, then:

```bash
k replace --force -f broken-scheduling.yaml
```
</details>

**Task 4.** Apply [broken-probe.yaml](broken-probe.yaml). The pods are Running but never Ready. Fix them.

<details><summary>Answer</summary>

`k describe pod -l app=not-ready` shows the readiness probe failing on port 8080, but nginx listens on 80.

```bash
k patch deployment not-ready --type=json \
  -p='[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/port","value":80}]'
k rollout status deployment/not-ready
```
</details>

**Task 5.** Apply [broken-dns.yaml](broken-dns.yaml). In namespace `no-dns`, pod `client` can't look up any name. Fix it without deleting the policy.

<details><summary>Answer</summary>

The egress policy allows only TCP 443, so DNS on port 53 is blocked. Test with:

```bash
k exec -n no-dns client -- nslookup kubernetes.default.svc.cluster.local
```

Add a second policy that allows DNS. Use the `allow-dns` policy in [default-deny.yaml](../03-services-networking/default-deny.yaml) with `namespace: no-dns`.
</details>

## Practice files

| File | What it shows |
|---|---|
| [broken.yaml](broken.yaml) | Task 1: three faults in one app |
| [broken-scheduling.yaml](broken-scheduling.yaml) | Task 3: pod stuck in Pending |
| [broken-probe.yaml](broken-probe.yaml) | Task 4: Running but not Ready |
| [broken-dns.yaml](broken-dns.yaml) | Task 5: DNS lookups fail |

## Official docs

- [Debug pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)
- [Debug Services](https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/)
- [Debug running pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/)
- [Troubleshoot clusters](https://kubernetes.io/docs/tasks/debug/debug-cluster/)
- [Debug nodes with crictl](https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/)
- [Debug DNS](https://kubernetes.io/docs/tasks/administer-cluster/dns-debugging-resolution/)
