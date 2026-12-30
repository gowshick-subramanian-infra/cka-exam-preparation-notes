# 07: Command sheet

Commands grouped by the job you're doing. `k` is an alias for `kubectl`, and words in `<ANGLE BRACKETS>` are yours to replace.

**Jump to:** [Context](#context-and-namespace) · [Look](#look-at-things) · [Pods](#pods-logs-and-shells) · [Rollouts](#deployments-and-rollouts) · [Config](#configmaps-and-secrets) · [Network](#services-dns-and-network-policy) · [Storage](#storage) · [RBAC](#rbac) · [Nodes](#nodes-and-scheduling) · [Control plane](#control-plane-on-the-node) · [Output](#shape-the-output) · [Symptom lookup](#symptom-to-command)

## Context and namespace

Check these first. Many mistakes are the right command on the wrong cluster.

```bash
k config current-context
k config get-contexts
k config use-context <CONTEXT>
k config set-context --current --namespace=<NAMESPACE>
k cluster-info
```

## Look at things

```bash
k get pods -A -o wide                                  # node and IP for every pod
k get all -n <NAMESPACE>                               # leaves out ConfigMaps, Secrets, PVCs, RBAC
k describe <KIND> <NAME>                               # events are at the bottom
k get events -A --sort-by=.lastTimestamp
k events -n <NAMESPACE> --for=pod/<POD> --watch        # events for one object
k get pods -A --field-selector=status.phase=Pending
k api-resources --namespaced=true                      # every namespaced type
k explain deployment.spec.strategy
```

## Pods, logs and shells

```bash
k logs <POD> -c <CONTAINER> -f --tail=50
k logs <POD> --previous                                # the container that crashed
k logs deploy/<NAME> --all-pods --prefix
k logs -l app=<LABEL> --since=10m
k exec -it <POD> -- sh
k cp <NAMESPACE>/<POD>:/path/file ./file               # needs tar in the container

# No shell in the image? Attach a debug container.
k debug -it <POD> --image=busybox:1.36 --target=<CONTAINER>
# Pod crashes too fast? Debug a copy of it.
k debug <POD> -it --copy-to=<POD>-debug --container=<CONTAINER> -- sh
# Throwaway client pod
k run tmp --rm -it --restart=Never --image=busybox:1.36 -- sh
```

## Deployments and rollouts

```bash
k create deployment web --image=nginx:1.27 --replicas=3
k set image deployment/web nginx=nginx:1.28
k set resources deployment/web --requests=cpu=100m,memory=64Mi --limits=memory=128Mi
k set env deployment/web MODE=prod
k rollout status deployment/web --timeout=120s
k rollout history deployment/web --revision=2
k rollout undo deployment/web
k rollout restart deployment/web                       # new pods, same spec
k rollout pause deployment/web                         # then resume, to batch changes
k diff -f app.yaml                                     # what apply would change
k apply -f app.yaml --dry-run=server                   # full API validation, saves nothing
```

## ConfigMaps and Secrets

```bash
k create configmap app --from-file=app.conf --from-literal=MODE=prod
k create secret generic db --from-literal=PASSWORD=change-me
k create secret tls web-tls --cert=tls.crt --key=tls.key
k create secret docker-registry pull --docker-server=<HOST> --docker-username=<USER> --docker-password=<PASSWORD>
k get secret db -o jsonpath='{.data.PASSWORD}' | base64 -d
```

## Services, DNS and network policy

```bash
k expose deployment web --port=80 --target-port=8080
k get endpointslices -l kubernetes.io/service-name=web # no addresses: wrong selector. Lists pods that aren't Ready too
k port-forward svc/web 8080:80
k run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://web.<NAMESPACE>
k run dns --rm -it --restart=Never --image=busybox:1.36 -- nslookup web.<NAMESPACE>.svc.cluster.local
k logs -n kube-system -l k8s-app=kube-dns
k get networkpolicy -A
k describe networkpolicy <NAME>                        # shows the rules in plain words
```

DNS names: `<SERVICE>` works in the same namespace, `<SERVICE>.<NAMESPACE>` from anywhere in the cluster.

## Storage

```bash
k get pv,pvc,storageclass -A
k describe pvc <NAME>                                  # why it's Pending
k get pv <NAME> -o jsonpath='{.spec.persistentVolumeReclaimPolicy}'
k patch pvc <NAME> -p '{"spec":{"resources":{"requests":{"storage":"5Gi"}}}}'   # needs allowVolumeExpansion
```

## RBAC

```bash
k auth whoami
k auth can-i --list -n <NAMESPACE>
k auth can-i delete pods -n <NAMESPACE> --as=system:serviceaccount:<NAMESPACE>:<SA>
k create role reader --verb=get,list,watch --resource=pods -n <NAMESPACE>
k create rolebinding reader --role=reader --serviceaccount=<NAMESPACE>:<SA> -n <NAMESPACE>
k create token <SA> -n <NAMESPACE> --duration=1h
```

## Nodes and scheduling

```bash
k get nodes -o wide
k describe node <NODE>                                 # conditions, taints, allocated resources
k top nodes && k top pods -A --sort-by=memory          # needs metrics-server
k cordon <NODE>                                        # no new pods
k drain <NODE> --ignore-daemonsets --delete-emptydir-data
k uncordon <NODE>
k taint node <NODE> gpu=true:NoSchedule                # add
k taint node <NODE> gpu=true:NoSchedule-               # remove
k label node <NODE> disk=ssd
k debug node/<NODE> -it --image=busybox:1.36           # node's files are under /host
```

`--delete-emptydir-data` throws away `emptyDir` contents. Check what uses them before running it on a cluster that matters.

## Control plane, on the node

```bash
sudo systemctl status kubelet containerd
sudo journalctl -u kubelet --since "10 min ago" --no-pager
sudo crictl ps -a
sudo crictl logs <CONTAINER-ID>
sudo ls /etc/kubernetes/manifests
sudo kubeadm certs check-expiration
k get --raw='/readyz?verbose'                          # API server health, check by check
```

## Shape the output

```bash
k get pods -o name
k get pods --show-labels
k get pods -L app,tier
k get pods -o custom-columns=NAME:.metadata.name,NODE:.spec.nodeName,IMAGE:.spec.containers[*].image
k get nodes -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.nodeInfo.kubeletVersion}{"\n"}{end}'
k get pods -A --sort-by='.status.containerStatuses[0].restartCount'
k get pods -A -o json | jq -r '.items[] | select(.spec.containers[].resources.limits.memory == null) | .metadata.namespace + "/" + .metadata.name'
```

The last one lists pods that have a container with no memory limit.

## Symptom to command

| What you see | Run first | Practise it |
|---|---|---|
| `Pending`, with events | `k describe pod <POD>` | [03](../09-troubleshooting-scenarios/README.md#03-storage-that-never-arrives), [11](../09-troubleshooting-scenarios/README.md#11-the-third-replica) |
| `Pending`, with no events | `k get pods -n kube-system` | [14](../09-troubleshooting-scenarios/README.md#14-pending-with-no-events) |
| Fewer pods than replicas | `k describe rs -l app=<LABEL>` | [02](../09-troubleshooting-scenarios/README.md#02-the-missing-pod) |
| `CrashLoopBackOff`, exit 137 | `k describe pod <POD>`, Last State | [01](../09-troubleshooting-scenarios/README.md#01-restarts-every-few-seconds), [08](../09-troubleshooting-scenarios/README.md#08-killed-while-starting) |
| `CreateContainerConfigError` | `k describe pod <POD>` | [10](../09-troubleshooting-scenarios/README.md#10-blocked-by-its-own-security-setting) |
| Stuck in `Init:0/1` | `k logs <POD> -c <INIT-CONTAINER>` | [09](../09-troubleshooting-scenarios/README.md#09-stuck-in-init) |
| HTTP 403 from the API | `k auth can-i ... --as=...` | [04](../09-troubleshooting-scenarios/README.md#04-forbidden) |
| Connection times out | `k get networkpolicy -A` | [05](../09-troubleshooting-scenarios/README.md#05-frontend-times-out) |
| Name doesn't resolve | `k exec <POD> -- nslookup <NAME>` | [12](../09-troubleshooting-scenarios/README.md#12-bad-address), [15](../09-troubleshooting-scenarios/README.md#15-no-names-anywhere) |
| Drain never finishes | `k get pdb -A` | [06](../09-troubleshooting-scenarios/README.md#06-the-drain-that-never-ends) |
| Namespace stuck `Terminating` | `k describe ns <NAMESPACE>` | [07](../09-troubleshooting-scenarios/README.md#07-a-namespace-that-wont-die) |
| Node `NotReady` | `k describe node <NODE>` | [13](../09-troubleshooting-scenarios/README.md#13-node-notready) |

## Official docs

- [kubectl quick reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)
- [kubectl command reference](https://kubernetes.io/docs/reference/kubectl/generated/)
- [JSONPath support](https://kubernetes.io/docs/reference/kubectl/jsonpath/)
