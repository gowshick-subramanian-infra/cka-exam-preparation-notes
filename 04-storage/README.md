# 04: Storage (10%)

## How the pieces fit

**Pod** uses a **PVC** (the request), which binds to a **PV** (the storage). A **StorageClass** can create the PV automatically.

## Access modes

| Mode | Short | Meaning |
|---|---|---|
| ReadWriteOnce | RWO | Read-write by one **node** (several pods on it can share) |
| ReadOnlyMany | ROX | Read-only by many nodes |
| ReadWriteMany | RWX | Read-write by many nodes |
| ReadWriteOncePod | RWOP | Read-write by one pod only |

## Reclaim policy: what happens when the PVC is deleted

- **Delete:** the PV and its storage are deleted. Default for dynamically created volumes.
- **Retain:** the PV and data stay, and the PV becomes Released. An admin must clean it up before reuse.

## StorageClass

```bash
k get storageclass
k describe pvc <NAME>
k get pv
```

- `volumeBindingMode: WaitForFirstConsumer` keeps the PVC Pending until a pod uses it. That is normal.
- A PVC with no `storageClassName` uses the default class. `storageClassName: ""` turns dynamic provisioning off.
- A volume can grow if the class has `allowVolumeExpansion: true`. It can't shrink.

YAML: [static-pv.yaml](static-pv.yaml)

## PVC stuck in Pending: check in this order

1. Is it `WaitForFirstConsumer` with no pod yet?
2. Does the StorageClass exist, and is its provisioner running?
3. For a static PV, do the class, access mode and size all match?

## Common mistakes

- Mounting the PV directly in the pod. Pods use the PVC.
- `storageClassName` differs between the PV and the PVC.
- Thinking RWO means one pod.

## Practice

**Task.** Create a 1Gi `hostPath` PV, a PVC that binds to it, and a pod that writes a file. Delete the pod, create it again and check that the file is still there.

<details><summary>Answer</summary>

```bash
k apply -f static-pv.yaml
k get pv,pvc                                   # Bound
k wait --for=condition=Ready pod/storage-demo
k exec storage-demo -- sh -c 'echo hello > /data/test.txt'
k delete pod storage-demo
k apply -f static-pv.yaml
k wait --for=condition=Ready pod/storage-demo
k exec storage-demo -- cat /data/test.txt
```

This works on a single-node cluster. `hostPath` data lives on one node, so use it only for practice.
</details>

## Practice files

| File | What it shows |
|---|---|
| [static-pv.yaml](static-pv.yaml) | PV, PVC and pod created by hand |
| [dynamic-pvc.yaml](dynamic-pvc.yaml) | Volume created by the default StorageClass |
| [storageclass.yaml](storageclass.yaml) | A class that waits for the first pod |
| [volume-types.yaml](volume-types.yaml) | emptyDir and projected volumes |

## Official docs

- [Persistent volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/)
- [Storage classes](https://kubernetes.io/docs/concepts/storage/storage-classes/)
- [Volumes](https://kubernetes.io/docs/concepts/storage/volumes/)
