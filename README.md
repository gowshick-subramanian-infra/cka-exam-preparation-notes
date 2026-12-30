# Certified Kubernetes Administrator (CKA): Notes, Home Lab and Practice

I'm Gowshick, a Senior Platform Engineer, and I've cleared the CKA (Certified Kubernetes Administrator) exam.
This repo organises the exam topics folder by folder, for my own revision and practice and for anyone preparing.

The topic folders have short notes, commands, YAML you can apply, common mistakes, and practice tasks with hidden answers.
The YAML follows the official [Kubernetes documentation](https://kubernetes.io/docs/), and each folder links to the pages it covers.

## Folders

| Folder | Exam weight | Topics |
|---|---|---|
| [00-exam-basics](00-exam-basics/) | - | Format, kubectl speed, time management |
| [01-cluster-architecture](01-cluster-architecture/) | 25% | RBAC, kubeadm, upgrades, etcd, Helm, Kustomize, CRDs |
| [02-workloads-scheduling](02-workloads-scheduling/) | 15% | Deployments, ConfigMaps, Secrets, autoscaling, scheduling |
| [03-services-networking](03-services-networking/) | 20% | Services, NetworkPolicy, Ingress, Gateway API, CoreDNS |
| [04-storage](04-storage/) | 10% | PV, PVC, StorageClass, access modes, reclaim policies |
| [05-troubleshooting](05-troubleshooting/) | 30% | Pods, nodes, control plane, services, DNS |
| [06-timed-practice](06-timed-practice/) | - | Ten tasks across all topics, with a script that checks your work |
| [07-command-sheet](07-command-sheet/) | - | Commands by task, and a symptom-to-command table |
| [08-home-lab](08-home-lab/) | - | Build a three-VM cluster with VirtualBox and Rocky Linux, step by step |
| [09-troubleshooting-scenarios](09-troubleshooting-scenarios/) | - | Fifteen broken setups with a script that starts, times and checks them |

Domains and weights follow the official CKA curriculum for Kubernetes v1.37, checked in December 2026.
Check the [CNCF curriculum](https://github.com/cncf/curriculum) for changes before your exam.

## How to use this repo

1. Read one folder's notes.
2. Apply the YAML on a practice cluster. [08-home-lab](08-home-lab/) shows how to build one on your own computer.
3. Try the practice tasks with a timer before opening the answers.
4. Work through the [troubleshooting scenarios](09-troubleshooting-scenarios/) without opening the answers.
5. Record what went wrong in [practice-log.md](practice-log.md).

If you have limited time, start with troubleshooting and cluster architecture. Together they are 55% of the exam.

## Exam rules

The practice tasks here are original. This repo has **no real exam questions**, because the exam's confidentiality agreement doesn't allow sharing them. Please don't add any.

Found a mistake? Open an issue or a pull request.
