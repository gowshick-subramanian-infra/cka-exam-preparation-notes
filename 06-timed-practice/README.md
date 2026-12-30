# 06: Timed practice

Ten original tasks across the exam topics. They are not real exam questions.
Try to finish in **60 minutes**, using only the official documentation.

```bash
kubectl apply -f setup.yaml      # start
./verify.sh                      # check your work
kubectl delete -f setup.yaml     # clean up
```

You need a practice cluster with a default StorageClass. The [home lab](../08-home-lab/) has one.

## Tasks

Each task uses its own namespace: task 1 uses `t1`, task 2 uses `t2`, and so on.

| # | Topic | Task |
|---|---|---|
| 1 | RBAC | Create service account `viewer`. Let it get and list pods in `t1`, and nothing more. |
| 2 | Deployments | Create Deployment `web` with image `nginx:1.27` and 3 replicas. During an update, no pod may be unavailable. |
| 3 | ConfigMaps | Create ConfigMap `settings` with `COLOR=blue`. Create pod `reader` (`busybox:1.36`, kept running) that has `COLOR` as an environment variable from the ConfigMap. |
| 4 | Sidecars | Create pod `logger`. Container `app` writes the date to `/logs/app.log` every 5 seconds. A sidecar `tailer`, made as a restartable init container, prints that file. |
| 5 | Services | Service `shop` has no endpoints. Fix the Service, not the Deployment. |
| 6 | NetworkPolicy | Create policy `deny-all` that blocks all incoming traffic to every pod. |
| 7 | Storage | Create PVC `data` (500Mi, ReadWriteOnce, default class). Mount it at `/data` in pod `db` (`busybox:1.36`, kept running). |
| 8 | Scheduling | Create pod `pinned` (`nginx:1.27`) that runs only on Linux nodes and tolerates the taint `gpu=true:NoSchedule`. |
| 9 | Jobs | Create Job `once` (`busybox:1.36`) that prints `done`, with at most 2 retries. |
| 10 | Troubleshooting | Deployment `api` keeps failing. Find the cause and fix it. |

Answers: [solutions.yaml](solutions.yaml) for tasks 1 to 4 and 6 to 9.

<details><summary>Answers for tasks 5 and 10</summary>

```bash
# Task 5: the Service selects app=store, but the pods are labelled app=shop
kubectl get endpointslices -n t5 -l kubernetes.io/service-name=shop
kubectl get pods -n t5 --show-labels
kubectl set selector service shop app=shop -n t5

# Task 10: the command is misspelled ("sleeep")
kubectl describe pod -n t10 -l app=api
kubectl patch deployment api -n t10 --type=json \
  -p='[{"op":"replace","path":"/spec/template/spec/containers/0/command/0","value":"sleep"}]'
```
</details>

`verify.sh` checks the main points, not every detail. For example, it checks that the NetworkPolicy exists with the right settings, but it doesn't send traffic.
