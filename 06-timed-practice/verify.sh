#!/usr/bin/env bash
# Checks the ten practice tasks. It only reads from the cluster and changes nothing.
set -u

pass=0
total=0

# check NAME WANTED ACTUAL
check() {
  total=$((total + 1))
  if [ "$2" = "$3" ]; then
    pass=$((pass + 1))
    echo "PASS  $1"
  else
    echo "FAIL  $1 (wanted '$2', got '$3')"
  fi
}

# get NAMESPACE RESOURCE JSONPATH
get() { kubectl get -n "$1" "$2" -o jsonpath="$3" 2>/dev/null; }

can_viewer() {
  kubectl auth can-i "$1" "$2" -n t1 --as=system:serviceaccount:t1:viewer 2>/dev/null
}

kubectl get namespace t1 >/dev/null 2>&1 || {
  echo "Can't find namespace t1. Is kubectl connected, and did you apply setup.yaml?" >&2
  exit 2
}

check "1  viewer exists" "viewer" "$(get t1 serviceaccount/viewer '{.metadata.name}')"
check "1  viewer can get pods" "yes" "$(can_viewer get pods)"
check "1  viewer can list pods" "yes" "$(can_viewer list pods)"
check "1  viewer can't delete pods" "no" "$(can_viewer delete pods)"
check "1  viewer can't list secrets" "no" "$(can_viewer list secrets)"

check "2  web image" "nginx:1.27" "$(get t2 deployment/web '{.spec.template.spec.containers[0].image}')"
check "2  web ready replicas" "3" "$(get t2 deployment/web '{.status.readyReplicas}')"
unavailable="$(get t2 deployment/web '{.spec.strategy.rollingUpdate.maxUnavailable}')"
check "2  web maxUnavailable" "0" "${unavailable%\%}"

check "3  settings COLOR" "blue" "$(get t3 configmap/settings '{.data.COLOR}')"
check "3  COLOR inside reader" "blue" "$(kubectl exec -n t3 reader -- printenv COLOR 2>/dev/null)"

check "4  tailer is a sidecar" "Always" "$(get t4 pod/logger '{.spec.initContainers[?(@.name=="tailer")].restartPolicy}')"
logs="$(kubectl logs -n t4 logger -c tailer --tail=1 2>/dev/null)"
check "4  tailer prints the log" "yes" "$([ -n "$logs" ] && echo yes || echo no)"

ready="$(kubectl get endpointslices -n t5 -l kubernetes.io/service-name=shop \
  -o jsonpath='{.items[*].endpoints[*].addresses[0]}' 2>/dev/null | wc -w | tr -d ' ')"
check "5  shop has endpoints" "2" "$ready"
check "5  Deployment labels unchanged" "shop" "$(get t5 deployment/shop '{.spec.template.metadata.labels.app}')"

check "6  policy covers every pod" "{}" "$(get t6 networkpolicy/deny-all '{.spec.podSelector}')"
types="$(get t6 networkpolicy/deny-all '{.spec.policyTypes[*]}')"
check "6  policy covers Ingress" "yes" "$(case " $types " in *" Ingress "*) echo yes ;; *) echo no ;; esac)"
check "6  policy has no allow rules" "" "$(get t6 networkpolicy/deny-all '{.spec.ingress}')"

check "7  PVC is bound" "Bound" "$(get t7 pvc/data '{.status.phase}')"
check "7  PVC size" "500Mi" "$(get t7 pvc/data '{.spec.resources.requests.storage}')"
volume="$(get t7 pod/db '{.spec.volumes[?(@.persistentVolumeClaim.claimName=="data")].name}')"
check "7  db mounts the PVC" "/data" "$(get t7 pod/db "{.spec.containers[0].volumeMounts[?(@.name==\"$volume\")].mountPath}")"

check "8  toleration" "NoSchedule" "$(get t8 pod/pinned '{.spec.tolerations[?(@.key=="gpu")].effect}')"
selector="$(get t8 pod/pinned '{.spec.nodeSelector.kubernetes\.io/os}')"
affinity="$(get t8 pod/pinned '{.spec.affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms[*].matchExpressions[?(@.key=="kubernetes.io/os")].values[*]}')"
check "8  Linux nodes only" "linux" "${selector:-$affinity}"
check "8  pinned is running" "Running" "$(get t8 pod/pinned '{.status.phase}')"

check "9  job completed" "1" "$(get t9 job/once '{.status.succeeded}')"
check "9  retry limit" "2" "$(get t9 job/once '{.spec.backoffLimit}')"

check "10 api ready replicas" "2" "$(get t10 deployment/api '{.status.readyReplicas}')"

echo
echo "$pass of $total checks passed"
[ "$pass" -eq "$total" ]
