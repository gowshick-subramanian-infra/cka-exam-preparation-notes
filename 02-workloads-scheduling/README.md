# 02: Workloads and scheduling (15%)

## Pick the right workload

| Need | Use |
|---|---|
| Stateless app | Deployment |
| Stable name and storage per pod | StatefulSet |
| One pod on every node | DaemonSet |
| Run once | Job |
| Run on a schedule | CronJob |

## Deployments: update and roll back

```bash
k create deployment web --image=nginx:1.27 --replicas=3
k set image deployment/web nginx=nginx:1.28
k rollout status deployment/web
k rollout history deployment/web
k rollout undo deployment/web --to-revision=1
k scale deployment/web --replicas=5
```

`maxSurge` is how many extra pods an update may create. `maxUnavailable` is how many may be missing.

## ConfigMaps and Secrets

```bash
k create configmap app-config --from-literal=MODE=prod
k create secret generic app-secret --from-literal=PASSWORD=change-me
```

- Values used as environment variables don't change until the pod restarts.
- Mounted files update after a short delay, except with `subPath`.
- Secret values are base64 encoded, which is not encryption.

YAML: [app.yaml](app.yaml)

## Autoscaling

```bash
k autoscale deployment web --cpu=70% --min=2 --max=6
k get hpa
```

CPU autoscaling needs metrics-server and a CPU **request** on the container. If the target shows `<unknown>`, check those two first. On older kubectl versions the flag is `--cpu-percent=70`.

YAML: [hpa.yaml](hpa.yaml)

## Scheduling

| Tool | Meaning |
|---|---|
| `nodeSelector` | Only nodes with this label |
| Node affinity | The same idea, with required and preferred rules |
| Taint | The node repels pods |
| Toleration | The pod may run on a tainted node, but isn't forced to |
| Topology spread | Spread pods across nodes or zones |

```bash
k label node <NODE> disk=ssd
k taint node <NODE> team=ml:NoSchedule
k taint node <NODE> team=ml:NoSchedule-     # the trailing minus removes it
```

YAML: [affinity.yaml](affinity.yaml)

## Requests, limits and probes

- The scheduler uses **requests**. The node enforces **limits**.
- Over the memory limit: the container is OOMKilled. Over the CPU limit: it is slowed down.
- **Readiness** fails: the pod stops receiving Service traffic. **Liveness** fails: the container restarts.
- **Startup** probe: holds back the other two while a slow app starts.

## Common mistakes

- Setting a toleration and expecting the pod to move to that node. Add affinity too.
- Changing a ConfigMap and forgetting `k rollout restart deployment/<NAME>`.
- Using the Deployment name in `k set image` where the container name belongs.

## Practice

**Task 1.** Create Deployment `api` (`nginx:1.27`, 3 replicas). Update it to a tag that doesn't exist, find the problem, then roll back.

<details><summary>Answer</summary>

```bash
k create deployment api --image=nginx:1.27 --replicas=3
k set image deployment/api nginx=nginx:no-such-tag
k get pods -l app=api            # ErrImagePull or ImagePullBackOff
k describe pod -l app=api        # read Events
k rollout undo deployment/api
k rollout status deployment/api
```
</details>

**Task 2.** Make a pod run only on nodes labelled `disk=ssd`. What happens if no node has the label?

<details><summary>Answer</summary>

Apply [affinity.yaml](affinity.yaml). The pod stays Pending and `k describe pod ssd-only` shows a scheduling message. Label a node and the pod is scheduled.
</details>

## Practice files

| File | What it shows |
|---|---|
| [app.yaml](app.yaml) | Deployment with a ConfigMap, Secret and probe |
| [hpa.yaml](hpa.yaml) | CPU autoscaling |
| [statefulset.yaml](statefulset.yaml) | Fixed pod names and one volume per pod |
| [daemonset.yaml](daemonset.yaml) | One pod on every node |
| [job-cronjob.yaml](job-cronjob.yaml) | Run once, and run on a schedule |
| [probes.yaml](probes.yaml) | Startup, readiness and liveness probes |
| [sidecar.yaml](sidecar.yaml) | A sidecar that reads the app log |
| [affinity.yaml](affinity.yaml) | Required node affinity |
| [taint-toleration.yaml](taint-toleration.yaml) | Toleration together with a nodeSelector |
| [topology-spread.yaml](topology-spread.yaml) | Spread pods evenly across nodes |
| [quota-limitrange.yaml](quota-limitrange.yaml) | Namespace quota and container defaults |

## Official docs

- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/)
- [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)
- [Sidecar containers](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/)
- [Autoscaling walkthrough](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale-walkthrough/)
- [Assign pods to nodes](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/)
- [Taints and tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/)
- [Resource quotas](https://kubernetes.io/docs/concepts/policy/resource-quotas/)
