# 09: Troubleshooting scenarios

Fifteen broken setups, written as tickets. You get the complaint, not the cause. A script starts each one, times you and checks your fix.

New to this? Do the five tasks in [05-troubleshooting](../05-troubleshooting/) first. These are harder and don't repeat them.

## How to use it

Build the [home lab](../08-home-lab/), log in to the `control` VM, then:

```bash
cd ~/notes/09-troubleshooting-scenarios
./lab.sh list
./lab.sh start 1      # breaks something and starts the clock
./lab.sh check 1      # tests the fix and prints a row for the practice log
./lab.sh clean 1      # removes it
```

1. Read the ticket and look around before changing anything.
2. Write down what you think is wrong, then prove it with a command.
3. Fix the cause. Removing the safeguard that exposed it doesn't count, and `check` tests for that.
4. Open the hint after 10 minutes and the answer after 20.
5. Fill in the [practice log](../practice-log.md) in your own words.

`k` is an alias for `kubectl`. Scenario `NN` uses namespace `sNN`. The script only talks to the `home-lab` cluster. Your own commands use your current context, so check that first with `k config current-context`.

Scenarios 13 to 15 break the cluster itself. Run them one at a time and clean up before the next.

---

## 01: Restarts every few seconds

> The `cache` app in `s01` was fine in testing. Here it keeps restarting and never finishes loading.

<details><summary>Hint</summary>

The log stops partway, with no error. Who ended the process? Look at Last State.
</details>

<details><summary>Answer</summary>

`k describe pod -n s01 -l app=cache` shows Last State `OOMKilled`, exit code 137. The app needs about 80 MiB and its limit is 64Mi.

```bash
k set resources deployment/cache -n s01 --requests=memory=128Mi --limits=memory=160Mi
```

**On a real cluster:** measure normal use with `k top pod` before choosing a limit. If memory keeps growing, a bigger limit only delays the next restart.
</details>

## 02: The missing pod

> We asked for three `web` pods in `s02`. There are two. Nothing is Pending and nothing has crashed.

<details><summary>Hint</summary>

If the third pod doesn't exist, it has no events. Which object was meant to create it?
</details>

<details><summary>Answer</summary>

`k describe rs -n s02 -l app=web` shows `FailedCreate` with `exceeded quota`. Each pod requests 200m CPU, so the third would take the total to 600m, over the 500m quota.

```bash
k patch resourcequota team-quota -n s02 -p '{"spec":{"hard":{"requests.cpu":"1"}}}'
k rollout restart deployment/web -n s02
```

The ReplicaSet retries by itself, but waits longer after each failure. The restart skips the wait.

**On a real cluster:** the quota usually belongs to someone else. Lowering an oversized request may be the better fix, but leave room for the extra pod a rolling update creates.
</details>

## 03: Storage that never arrives

> `store` in `s03` has been Pending since it was deployed. The same YAML works in our cloud cluster.

<details><summary>Hint</summary>

Follow the chain: pod, claim, StorageClass.
</details>

<details><summary>Answer</summary>

`k describe pvc data -n s03` says StorageClass `fast-ssd` isn't found. `k get storageclass` shows what this cluster has. A claim's class can't be changed once it's set, so recreate the claim:

```bash
k scale deployment/store -n s03 --replicas=0
k delete pvc data -n s03
k apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
  namespace: s03
spec:
  accessModes: ["ReadWriteOnce"]
  resources:
    requests:
      storage: 1Gi
EOF
k scale deployment/store -n s03 --replicas=1
```

With no class named, the claim uses the default one.

**On a real cluster:** deleting a claim that is Bound can delete its data. This one was never bound, so there was nothing to lose.
</details>

## 04: Forbidden

> `reporter` in `s04` should list pods. Its log shows HTTP 403 every time. Someone already gave it a Role.

<details><summary>Hint</summary>

There are two faults. Test as the service account with `k auth can-i`, and read both the Role and the RoleBinding.
</details>

<details><summary>Answer</summary>

1. The RoleBinding points to `reporter` in namespace `default`, not `s04`.
2. The Role allows `get` but not `list`. They are separate verbs.

```bash
k set subject rolebinding reporter -n s04 --serviceaccount=s04:reporter
k patch role pod-reader -n s04 --type=json \
  -p='[{"op":"replace","path":"/rules/0/verbs","value":["get","list"]}]'
k auth can-i list pods -n s04 --as=system:serviceaccount:s04:reporter
k logs -n s04 deploy/reporter --tail=3
```

`set subject` adds the right subject and keeps the wrong one. Remove it with `k edit rolebinding reporter -n s04`.

**On a real cluster:** don't bind `cluster-admin` to make a 403 go away.
</details>

## 05: Frontend times out

> `frontend` in `s05` can't reach `api`. The `api` pod is healthy. `batch` must stay blocked.

<details><summary>Hint</summary>

It times out instead of refusing the connection, so something is dropping the traffic. Compare labels.
</details>

<details><summary>Answer</summary>

The policy allows pods labelled `tier: frontend`. `k get pods -n s05 --show-labels` shows the frontend pod has `tier: web`.

```bash
k patch networkpolicy api-ingress -n s05 --type=json \
  -p='[{"op":"replace","path":"/spec/ingress/0/from/0/podSelector/matchLabels","value":{"app":"frontend"}}]'
k exec -n s05 deploy/frontend -- wget -qO- -T 3 http://api
```

**On a real cluster:** deleting the policy also "works", and opens the API to everything. Test what should be blocked as well as what should be allowed.
</details>

## 06: The drain that never ends

> We need to patch a node that runs a `web` pod from `s06`. The drain repeats the same message forever.

Find the node with `k get pods -n s06 -o wide`, then try it:

```bash
k drain <NODE> --ignore-daemonsets --delete-emptydir-data --timeout=60s
```

Finish the drain, keep the budget in place, and put the node back.

<details><summary>Hint</summary>

Read the message: something says the pod can't be evicted. `k get pdb -A`
</details>

<details><summary>Answer</summary>

The PodDisruptionBudget wants 2 pods available and there are only 2, so `ALLOWED DISRUPTIONS` is 0. Add a pod:

```bash
k scale deployment/web -n s06 --replicas=3
k rollout status deployment/web -n s06
k drain <NODE> --ignore-daemonsets --delete-emptydir-data
k uncordon <NODE>
```

If the drained node ran two of the three pods, the drain evicts one, waits for its replacement, then evicts the other.

**On a real cluster:** `minAvailable` equal to the replica count blocks every drain. Don't bypass it with `--disable-eviction`, because that deletes the pods without checking the budget.
</details>

## 07: A namespace that won't die

> Someone deleted namespace `s07`. It has been `Terminating` ever since.

<details><summary>Hint</summary>

`k describe ns s07` says what is left. `k get all` won't show it.
</details>

<details><summary>Answer</summary>

The namespace conditions mention a remaining finalizer, `example.com/cleanup`. Find the object that has it:

```bash
k api-resources --verbs=list --namespaced -o name |
  xargs -n 1 kubectl get -n s07 --ignore-not-found --show-kind --no-headers
k get configmap cleanup-record -n s07 -o yaml
```

The note in the ConfigMap says the controller that handled the finalizer was uninstalled, so nothing will ever remove it. Remove it yourself:

```bash
k patch configmap cleanup-record -n s07 --type=merge -p '{"metadata":{"finalizers":null}}'
```

**On a real cluster:** a finalizer often means something outside the cluster still needs cleaning up, such as a cloud disk. Check that first. Forcing the namespace itself to finalize leaves orphaned objects behind.
</details>

## 08: Killed while starting

> `slow` in `s08` takes about 45 seconds to load. It never gets there.

<details><summary>Hint</summary>

Exit code 137 again, but is it memory this time? Read the events.
</details>

<details><summary>Answer</summary>

The reason isn't `OOMKilled`. Events show `Liveness probe failed` and then the container being killed. The probe gives up after about 15 seconds. A startup probe holds the other probes back until the app is up:

```bash
k patch deployment slow -n s08 --type=json -p='[{"op":"add",
  "path":"/spec/template/spec/containers/0/startupProbe",
  "value":{"httpGet":{"path":"/","port":8080},"periodSeconds":5,"failureThreshold":24}}]'
k rollout status deployment/slow -n s08
```

That allows 120 seconds to start, and the liveness probe stays strict afterwards.

**On a real cluster:** removing the liveness probe hides the problem. A long `initialDelaySeconds` slows every restart, even the fast ones.
</details>

## 09: Stuck in Init

> `app` in `s09` shows `Init:0/1`. Redis is running, we checked.

<details><summary>Hint</summary>

Init containers have their own logs. Which name is it waiting for?
</details>

<details><summary>Answer</summary>

`k logs -n s09 deploy/app -c wait-for-cache --tail=5` shows it waiting for `cache`. `k get svc -n s09` shows the Service is named `redis`. The name comes from a ConfigMap:

```bash
k patch configmap app-config -n s09 -p '{"data":{"CACHE_HOST":"redis"}}'
k rollout restart deployment/app -n s09
```

The restart matters, because environment variables are read only when a container starts.
</details>

## 10: Blocked by its own security setting

> `worker` in `s10` shows `CreateContainerConfigError`. Security says it must not run as root.

<details><summary>Hint</summary>

There is no missing ConfigMap or Secret here. Read the event text.
</details>

<details><summary>Answer</summary>

The event says the container has `runAsNonRoot` and the image will run as root. The setting only checks the user. It doesn't choose one.

```bash
k patch deployment worker -n s10 \
  -p '{"spec":{"template":{"spec":{"securityContext":{"runAsUser":1000}}}}}'
k exec -n s10 deploy/worker -- id
```

**On a real cluster:** it's better for the image to set a non-root `USER`. If the app writes to a volume, it may also need `fsGroup`.
</details>

## 11: The third replica

> `web` in `s11` has two pods running and one Pending. We have plenty of CPU. Use what we have, no new nodes.

<details><summary>Hint</summary>

Count the nodes that can run it, then read the affinity rule. If your fix gets stuck, ask what the *old* pods are blocking.
</details>

<details><summary>Answer</summary>

The rule says two `web` pods may never share a node. There are two workers, and the control plane is tainted. Ask for an even spread instead:

```bash
k patch deployment web -n s11 --type=json -p='[
  {"op":"replace","path":"/spec/strategy/rollingUpdate/maxUnavailable","value":2},
  {"op":"remove","path":"/spec/template/spec/affinity"},
  {"op":"add","path":"/spec/template/spec/topologySpreadConstraints","value":[
    {"maxSkew":1,"topologyKey":"kubernetes.io/hostname","whenUnsatisfiable":"DoNotSchedule",
     "nodeTaintsPolicy":"Honor","labelSelector":{"matchLabels":{"app":"web"}}}]}]'
k rollout status deployment/web -n s11
k get pods -n s11 -o wide
```

**Why `maxUnavailable` changes:** a required anti-affinity rule works both ways. The old pods keep new `web` pods off their nodes, even though the new pods don't mind sharing. With the default setting, the update can't remove an old pod first, so it hangs.

**Why `nodeTaintsPolicy`:** by default the tainted control plane counts as an empty node, so the spread can never be even enough.

**Why not just prefer anti-affinity?** During the update, all three new pods can land on the first node that frees up. A preference doesn't stop that.
</details>

## 12: Bad address

> `frontend` in `s12` can't find `orders`. The orders team says their Service is up, and it is.

<details><summary>Hint</summary>

`k get svc -A | grep orders`
</details>

<details><summary>Answer</summary>

The Service is in namespace `s12-backend`. A short name only resolves in the pod's own namespace.

```bash
k set env deployment/frontend -n s12 ORDERS_URL=http://orders.s12-backend
k rollout status deployment/frontend -n s12
k logs -n s12 deploy/frontend --tail=3
```
</details>

## 13: Node NotReady

> A worker went `NotReady` a minute ago. Nobody admits to touching it.

<details><summary>Hint</summary>

`k describe node <NODE>` says the kubelet stopped reporting. Log in to it with `ssh <NODE>`.
</details>

<details><summary>Answer</summary>

```bash
ssh worker2
systemctl status kubelet
sudo journalctl -u kubelet --no-pager | tail -20
sudo systemctl start kubelet
```

The log ends with a normal stop, not a crash.

**On a real cluster:** find out why before restarting. A full disk, an expired certificate or a bad config file will stop it again. Pods on the node are evicted after about 5 minutes by default.
</details>

## 14: Pending with no events

> New pods in `s14` are Pending. `describe` shows no events at all. Existing apps are fine.

<details><summary>Hint</summary>

A pod that doesn't fit gets a `FailedScheduling` event. Who writes that event?
</details>

<details><summary>Answer</summary>

Nothing is scheduling. `k get pods -n kube-system` shows `kube-scheduler` crashing, and its log names an unknown flag.

```bash
sudo crictl ps -a --name kube-scheduler
sudo crictl logs <CONTAINER-ID>
sudo cp /etc/kubernetes/manifests/kube-scheduler.yaml /root/kube-scheduler.bak
sudo sed '/--no-such-flag/d' /root/kube-scheduler.bak | sudo tee /etc/kubernetes/manifests/kube-scheduler.yaml
```

The kubelet picks up the change by itself. It may take a minute, because the container has been backing off.

**On a real cluster:** keep backups outside the manifests folder. The kubelet tries to run whatever is in there.
</details>

## 15: No names anywhere

> Every app started failing at once with "bad address". IP addresses still work.

Test from the `client` pod in `s15`.

<details><summary>Hint</summary>

When every namespace fails together, look at what they share: `k get pods,endpointslices -n kube-system -l k8s-app=kube-dns`
</details>

<details><summary>Answer</summary>

There are no CoreDNS pods, because the Deployment was scaled to 0.

```bash
k get deployment coredns -n kube-system
k scale deployment/coredns -n kube-system --replicas=2
k rollout status deployment/coredns -n kube-system
k exec -n s15 client -- nslookup kubernetes.default.svc.cluster.local
```

**On a real cluster:** find out what scaled it, or it will happen again. `k get deployment coredns -n kube-system --show-managed-fields -o yaml` can show which client last changed it.
</details>

---

## Write it up

After a scenario, a few lines in your own words are worth more than the fix. This shape works for real incidents too:

```text
Symptom:    what the user saw
Cause:      what was wrong, in one sentence
Evidence:   the command and line that proved it
Fix:        what I changed
Prevention: what would have caught it earlier
```

## Official docs

- [Debug pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)
- [Resource quotas](https://kubernetes.io/docs/concepts/policy/resource-quotas/)
- [Configure probes](https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/)
- [Disruptions and PodDisruptionBudgets](https://kubernetes.io/docs/concepts/workloads/pods/disruptions/)
- [Finalizers](https://kubernetes.io/docs/concepts/overview/working-with-objects/finalizers/)
- [Affinity and anti-affinity](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/)
- [Security context](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/)
- [DNS for Services and pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
