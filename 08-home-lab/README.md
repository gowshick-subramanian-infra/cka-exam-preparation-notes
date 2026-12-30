# 08: Home lab with VirtualBox and Rocky Linux

Build a small Kubernetes cluster on your own computer. It's free, it's yours, and you can break it safely.

You will make three virtual machines (VMs). A VM is a computer that runs in a window on your computer.

| VM | Job | Address |
|---|---|---|
| `control` | Runs the cluster and takes your commands | 10.10.10.11 |
| `worker1` | Runs your apps | 10.10.10.12 |
| `worker2` | Runs your apps | 10.10.10.13 |

**You need**

- A computer with 16 GB of memory and about 60 GB of free disk space.
- Two or three hours the first time.

**Only 8 GB of memory?** Make `control` and `worker1` only. Everything works except scenarios 6, 11 and 13 in the next folder.

## Step 1: Download two things

1. [VirtualBox](https://www.virtualbox.org/wiki/Downloads). Install it with the default options.
2. [Rocky Linux 9](https://rockylinux.org/download), the **Minimal** ISO. Choose version 9, not 10. Version 10 needs a newer type of processor, which VirtualBox can't always provide.

Pick the file for your processor: x86_64 for Intel and AMD, ARM (aarch64) for Apple M-series Macs.

## Step 2: Make a network for the VMs

The VMs need to talk to each other and reach the internet. Open a terminal on **your computer** and run:

```bash
VBoxManage natnetwork add --netname k8s-net --network "10.10.10.0/24" --enable --dhcp on
VBoxManage natnetwork modify --netname k8s-net --port-forward-4 "control:tcp:[127.0.0.1]:2211:[10.10.10.11]:22"
VBoxManage natnetwork modify --netname k8s-net --port-forward-4 "worker1:tcp:[127.0.0.1]:2212:[10.10.10.12]:22"
VBoxManage natnetwork modify --netname k8s-net --port-forward-4 "worker2:tcp:[127.0.0.1]:2213:[10.10.10.13]:22"
```

The last three lines let you log in to the VMs from your own terminal later.

**On Windows**, open PowerShell, run `cd "C:\Program Files\Oracle\VirtualBox"` first, and type `.\VBoxManage` instead of `VBoxManage`.

## Step 3: Make the first VM

In VirtualBox, click **New** and set:

| Setting | Value |
|---|---|
| Name | `control` |
| ISO image | The Rocky Linux file you downloaded |
| Unattended installation | Off, so you can choose the options yourself |
| Memory | 3072 MB |
| Processors | 2 |
| Disk | 20 GB |

Then open **Settings > Network** for the VM. Set **Attached to** to `NAT Network` and **Name** to `k8s-net`.

Start the VM and choose **Install Rocky Linux**. In the installer:

1. **Installation Destination:** open it and click Done.
2. **Network & Host Name:** make sure the switch is on.
3. **Software Selection:** Minimal Install.
4. **User Creation:** make a user called `lab`, give it a password, and tick **Make this user administrator**.
5. Click **Begin Installation**, and reboot when it finishes.

## Step 4: Install the Kubernetes tools

Log in as `lab` in the VM window and type:

```bash
sudo dnf install -y git
git clone https://github.com/gowshick-subramanian-infra/cka-exam-preparation-notes notes
cd notes/08-home-lab
sudo ./1-prepare.sh
sudo poweroff
```

[1-prepare.sh](1-prepare.sh) changes a few Linux settings and installs the Kubernetes tools. It takes a few minutes.

## Step 5: Copy the VM twice

You don't need to install Linux again. In VirtualBox, right-click `control` and choose **Clone**:

- Name the copy `worker1`.
- Choose **Generate new MAC addresses for all network adapters**.
- Choose **Full clone**.

Do it again for `worker2`. You can lower the memory of both workers to 2048 MB in **Settings > System**.

## Step 6: Give each VM its own name

All three VMs think they are the same machine, so fix that. Start **one VM at a time**, log in, and run the line for that VM. It restarts by itself.

```bash
sudo ~/notes/08-home-lab/2-name-node.sh control     # in the control VM
sudo ~/notes/08-home-lab/2-name-node.sh worker1     # in the worker1 VM
sudo ~/notes/08-home-lab/2-name-node.sh worker2     # in the worker2 VM
```

From now on you can use your own terminal, where copy and paste works:

```bash
ssh -p 2211 lab@127.0.0.1     # control
ssh -p 2212 lab@127.0.0.1     # worker1
ssh -p 2213 lab@127.0.0.1     # worker2
```

## Step 7: Start the cluster

On **control**:

```bash
cd ~/notes/08-home-lab
./3-start-cluster.sh
```

At the end it prints a long line that starts with `sudo kubeadm join`. Copy it and run it on **worker1** and **worker2**.

Then, back on **control**:

```bash
./4-add-ons.sh
source ~/.bashrc
kubectl get nodes
```

You should see three nodes, all `Ready`. That's a real Kubernetes cluster, and you built it.

**Take a snapshot now.** Shut the VMs down, then use **Snapshots > Take** on each one. If you break something badly, restore all three snapshots and carry on.

## The flow in one view

The same steps as plain text, so you can copy them into your own notes.

```text
================================================================================
                               BUILD THE HOME LAB
================================================================================

[ 1. PREPARE ONE VM ]
=====================
Purpose: Install everything once.

  YOUR COMPUTER
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. Download                                                                  │
│    - VirtualBox, and the Rocky Linux 9 Minimal ISO.                          │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. Make the Network                                                          │
│    - VBoxManage creates k8s-net, 10.10.10.0/24.                              │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. Make the VM Called control                                                │
│    - 3072 MB memory, 2 processors, 20 GB disk, network k8s-net.              │
│    - Install Rocky Linux, with an administrator user called lab.             │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 4. Install the Kubernetes Tools                                              │
│    - sudo ./1-prepare.sh                                                     │
│    - sudo poweroff                                                           │
└──────────────────────────────────────────────────────────────────────────────┘


[ 2. MAKE THREE VMS ]
=====================
Purpose: Copy the VM, then give each one its own name.

  THE FIRST VM IS OFF
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. Clone It Twice                                                            │
│    - worker1 and worker2. Full clone, with new MAC addresses.                │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. Name Each VM, One at a Time                                               │
│      sudo ~/notes/08-home-lab/2-name-node.sh control   10.10.10.11           │
│      sudo ~/notes/08-home-lab/2-name-node.sh worker1   10.10.10.12           │
│      sudo ~/notes/08-home-lab/2-name-node.sh worker2   10.10.10.13           │
└──────────────────────────────────────────────────────────────────────────────┘


[ 3. START THE CLUSTER ]
========================
Purpose: Join the three VMs into one cluster.

  ALL THREE VMS ARE RUNNING
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. On control                                                                │
│    - ./3-start-cluster.sh                                                    │
│    - It prints a line that starts with: sudo kubeadm join                    │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. On worker1 and worker2                                                    │
│    - Run that line.                                                          │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. Back on control                                                           │
│    - ./4-add-ons.sh                                                          │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 4. Check                                                                     │
│    - kubectl get nodes                                                       │
│    - Three nodes, all Ready. Take a snapshot now.                            │
└──────────────────────────────────────────────────────────────────────────────┘

================================================================================
```

## Your first exercises

Run these on **control**. In these notes, `k` is short for `kubectl`.

### 1. Look around

```bash
k get nodes -o wide
k get pods -A
```

A **node** is one of your VMs. A **pod** is a running app. The pods you see now are the ones that keep Kubernetes itself going.

### 2. Run an app

```bash
k create deployment web --image=nginx:1.27 --replicas=2
k expose deployment web --port=80 --type=NodePort
k get pods -o wide
k get service web
```

The service shows a port such as `80:31234`. Use the second number:

```bash
curl http://worker1:<PORT>
```

You should see the nginx welcome page as text.

### 3. Delete a pod and watch it come back

```bash
k get pods
k delete pod <POD NAME>
k get pods
```

There are still two pods, and one is new. You asked for two, so Kubernetes keeps two.

### 4. Run more copies

```bash
k scale deployment web --replicas=4
k get pods -o wide
```

Look at the NODE column to see where they run.

### 5. Update it, then break it and undo

```bash
k set image deployment/web nginx=nginx:1.28
k rollout status deployment/web

k set image deployment/web nginx=nginx:oops      # this version doesn't exist
k get pods                                       # one new pod fails, the old ones still work
k rollout undo deployment/web
```

### 6. Turn off a worker

Shut down `worker2` in VirtualBox, then keep checking on control:

```bash
k get nodes
k get pods -o wide
```

The node becomes `NotReady` in about a minute. After about five more, its pods are replaced on `worker1`. Start `worker2` again when you're done.

### Clean up

```bash
k delete deployment web
k delete service web
```

## What next?

1. Write what you did in the [practice log](../practice-log.md), including what went wrong.
2. Try the tasks in [05-troubleshooting](../05-troubleshooting/).
3. Then try the [troubleshooting scenarios](../09-troubleshooting-scenarios/), where a script breaks the cluster and you fix it.

## If something goes wrong

| Problem | Try this |
|---|---|
| The VM won't start and mentions VT-x or AMD-V | Turn on virtualization in your computer's BIOS settings |
| `VBoxManage` isn't found | On Windows, see the note in step 2 |
| `ssh` doesn't connect | Check that the VM is running and that you did step 6 on it |
| A node stays `NotReady` for over five minutes | Restart that VM |
| `kubeadm join` says the token has expired | On control, run `sudo kubeadm token create --print-join-command` |
| You want to start again | Run `sudo kubeadm reset -f` on every VM, delete `~/.kube` on control, then repeat step 7 |

## What the scripts do

| File | Run it on | What it does |
|---|---|---|
| [1-prepare.sh](1-prepare.sh) | The first VM | Turns off swap, installs containerd and the Kubernetes tools |
| [2-name-node.sh](2-name-node.sh) | Every VM | Sets the name and address |
| [3-start-cluster.sh](3-start-cluster.sh) | control | Starts Kubernetes and adds the network |
| [4-add-ons.sh](4-add-ons.sh) | control | Adds storage and `kubectl top` |

They turn off the firewall and relax SELinux to keep things simple. That's fine for a lab on your own computer, but don't do it on a real server.

## Official docs

- [Install kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/)
- [Create a cluster with kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/create-cluster-kubeadm/)
- [VirtualBox networking](https://www.virtualbox.org/manual/ch06.html)
- [Rocky Linux documentation](https://docs.rockylinux.org/)
- [Calico requirements](https://docs.tigera.io/calico/latest/getting-started/kubernetes/requirements)
