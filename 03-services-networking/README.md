# 03: Services and networking (20%)

## Service types

| Type | Reachable from |
|---|---|
| ClusterIP (default) | Inside the cluster |
| NodePort | `<NODE-IP>:30000-32767` |
| LoadBalancer | Outside, through a cloud or bare-metal load balancer |
| Headless (`clusterIP: None`) | Inside; DNS returns the pod IPs |

`port` is the Service's port. `targetPort` is the container's port.

```bash
k expose deployment web --port=80 --target-port=80
k get endpointslices -l kubernetes.io/service-name=web
k run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://web
```

No addresses means the selector doesn't match the pod labels. This list also shows pods that aren't Ready, so check `Endpoints` in `k describe service web`: only Ready pods appear there.

## DNS

- Service: `<SERVICE>.<NAMESPACE>.svc.cluster.local`
- The same namespace can use just `<SERVICE>`.

```bash
k -n kube-system get pods -l k8s-app=kube-dns
k -n kube-system get configmap coredns -o yaml
k run dns --rm -it --restart=Never --image=busybox:1.36 -- nslookup kubernetes.default.svc.cluster.local
```

## NetworkPolicy

- With no policy, all traffic is allowed.
- Once a policy selects a pod for a direction, only listed traffic is allowed in that direction.
- Policies add together. There is no deny rule.
- The CNI plugin must support them, or they do nothing.

The difference that catches people:

```yaml
# AND: these pods, only in these namespaces
- namespaceSelector: {matchLabels: {team: a}}
  podSelector: {matchLabels: {app: web}}

# OR: any pod in these namespaces, or these pods in this namespace
- namespaceSelector: {matchLabels: {team: a}}
- podSelector: {matchLabels: {app: web}}
```

If you deny egress, allow DNS on port 53 (UDP and TCP), or names stop resolving.

YAML: [networkpolicy.yaml](networkpolicy.yaml)

## Ingress and Gateway API

| Ingress | Gateway API |
|---|---|
| Needs an Ingress controller | Needs the CRDs and a Gateway controller |
| `IngressClass` | `GatewayClass` |
| One resource for listener and routes | `Gateway` for the listener, `HTTPRoute` for the routes |

```bash
k create ingress web --rule="web.example.com/*=web:80" --class=<CLASS>
k get gatewayclass,gateway,httproute
k describe httproute web      # check Accepted and ResolvedRefs
```

YAML: [ingress.yaml](ingress.yaml), [gateway.yaml](gateway.yaml)

## The flow in one view

The same steps as plain text, so you can copy them into your own notes.

```text
================================================================================
                           HOW A REQUEST FINDS A POD
================================================================================

[ 1. THE NORMAL PATH ]
======================
Purpose: Go from a name to a container.

  A POD CALLS http://web
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. DNS                                                                       │
│    - CoreDNS turns the name web into the Service IP.                         │
│    - From another namespace, use web.<NAMESPACE>.svc.cluster.local           │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. Service                                                                   │
│    - Receives the traffic on port.                                           │
│    - Picks one of its endpoints: Ready pods whose labels match the selector. │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. NetworkPolicy                                                             │
│    - No policy selects the pod: all traffic is allowed.                      │
│    - A policy selects it: only the listed traffic is allowed.                │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 4. Pod                                                                       │
│    - The container answers on targetPort.                                    │
└──────────────────────────────────────────────────────────────────────────────┘


[ 2. IT DOESN'T ANSWER ]
========================
Purpose: Check the same path, starting from the pod.

  THE REQUEST FAILS
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 1. Is the Pod Ready?                                                         │
│    - k get pods -o wide                                                      │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 2. Does the Service Have Endpoints?                                          │
│    - k describe service web                                                  │
│    - Endpoints is empty: the selector doesn't match, or no pod is Ready.     │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 3. Is targetPort Right?                                                      │
│    - It must be the port that the app listens on.                            │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 4. Does DNS Work?                                                            │
│    - Egress denied? Allow port 53, UDP and TCP.                              │
└──────┬───────────────────────────────────────────────────────────────────────┘
       │
       ▼
┌──────────────────────────────────────────────────────────────────────────────┐
│ 5. Is a NetworkPolicy Blocking It?                                           │
│    - k get networkpolicy                                                     │
└──────────────────────────────────────────────────────────────────────────────┘

================================================================================
```

## Common mistakes

- Service selector doesn't match the pod labels.
- Wrong `targetPort`.
- Ingress created without a controller or class.
- NetworkPolicy created in the wrong namespace.

## Practice

**Task 1.** Allow only pods labelled `role=frontend` to reach pods labelled `app=db` on TCP 5432, in the same namespace.

<details><summary>Answer</summary>

Apply [networkpolicy.yaml](networkpolicy.yaml), then test from one pod with the label and one without it.
</details>

**Task 2.** Create a Service with the wrong selector. Find the fault using only `kubectl`, then fix it.

<details><summary>Answer</summary>

```bash
k create deployment shop --image=nginx:1.27
k expose deployment shop --port=80 --selector=app=wrong
k get endpointslices -l kubernetes.io/service-name=shop    # no addresses
k get pods --show-labels
k set selector service shop app=shop
```
</details>

## Practice files

| File | What it shows |
|---|---|
| [service-types.yaml](service-types.yaml) | ClusterIP, NodePort and headless Services |
| [networkpolicy.yaml](networkpolicy.yaml) | Allow only the frontend to reach the database |
| [default-deny.yaml](default-deny.yaml) | Block everything, then allow DNS |
| [ingress.yaml](ingress.yaml) | Host and path routing with Ingress |
| [gateway.yaml](gateway.yaml) | The same routing with the Gateway API |

## Official docs

- [Services](https://kubernetes.io/docs/concepts/services-networking/service/)
- [Network policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)
- [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)
- [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/)
- [DNS for Services and pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
