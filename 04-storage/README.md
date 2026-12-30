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

## The flow in one view

The same steps as plain text, so you can copy them into your own notes.

```text
================================================================================
                             HOW A POD GETS A DISK
================================================================================

[ 1. DYNAMIC STORAGE ]
======================
Purpose: Let a StorageClass make the volume.

  YOU APPLY A PVC AND A POD
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. PVC: the Request                                                          │
│    - Asks for a size, an access mode and a StorageClass.                     │
│    - No class named: the default class is used.                              │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. StorageClass Decides When                                                 │
│      Immediate            : the volume is made straight away                 │
│      WaitForFirstConsumer : the PVC waits until a pod uses it. Normal.       │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. PV: the Volume                                                            │
│    - The provisioner creates the PV, and the PVC becomes Bound.              │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 4. Pod                                                                       │
│    - Mounts the PVC, never the PV.                                           │
└──────────────────────────────────────────────────────────────────────────────┘


[ 2. THE PVC IS DELETED ]
=========================
Purpose: Know what happens to the data.

  YOU DELETE THE PVC
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. The Reclaim Policy Decides                                                │
│      Delete : the PV and its data are deleted                                │
│      Retain : the data stays, and the PV becomes Released                    │
└──────────────────────────────────────────────────────────────────────────────┘


[ 3. THE PVC STAYS PENDING ]
============================
Purpose: Check in this order.

  k describe pvc <NAME>
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. Waiting for the First Pod?                                                │
│    - Normal. Create the pod.                                                 │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. Does the StorageClass Exist?                                              │
│    - k get storageclass                                                      │
│    - Is its provisioner running?                                             │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. Static PV?                                                                │
│    - The class, access mode and size must all match.                         │
└──────────────────────────────────────────────────────────────────────────────┘

================================================================================
```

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
