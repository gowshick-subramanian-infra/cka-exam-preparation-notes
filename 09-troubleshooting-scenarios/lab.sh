#!/usr/bin/env bash
# Starts, checks and cleans up the troubleshooting scenarios.
# Usage: ./lab.sh list | start N | check N | clean N
#
# Run it on the control VM of the home lab.
# Every command goes to the home-lab context, whatever your current context is,
# so a scenario can't land on another cluster by accident. To use a different
# practice cluster for 01 to 12 (03 needs a default StorageClass): LAB_CONTEXT=<context> ./lab.sh start 1
set -euo pipefail

cd "$(dirname "$0")"
context="${LAB_CONTEXT:-home-lab}"
control_plane=control
worker=worker2
scheduler=/etc/kubernetes/manifests/kube-scheduler.yaml

usage() { echo "Usage: $0 list | start N | check N | clean N" >&2; exit 2; }
die() { echo "$*" >&2; exit 1; }

kc() { kubectl --context "$context" "$@"; }

# get NAMESPACE RESOURCE JSONPATH: prints nothing if it doesn't exist
get() { kc get -n "$1" "$2" -o jsonpath="$3" 2>/dev/null || true; }

# yesno COMMAND...: prints yes if it succeeds, otherwise no
yesno() { if "$@" >/dev/null 2>&1; then echo yes; else echo no; fi; }

failed=0
# expect NAME WANTED ACTUAL
expect() {
  if [ "$2" = "$3" ]; then
    echo "PASS  $1"
  else
    echo "FAIL  $1 (wanted '$2', got '$3')"
    failed=1
  fi
}

ready() { get "$1" "deployment/$2" '{.status.readyReplicas}'; }

title() {
  sed -n "s/^## $1: //p" README.md
}

need_home_lab() {
  [ "$context" = home-lab ] || die "Scenario $n changes a node, so it only runs on the home lab."
}

need_control() {
  need_home_lab
  sudo test -f "$scheduler" || die "Run scenario $n on the control VM."
}

can_reporter() {
  yesno kc auth can-i "$1" pods -n s04 --as=system:serviceaccount:s04:reporter
}

restore_scheduler() {
  sudo sh -c \
    "sed '/--no-such-flag/d' $scheduler > /root/scheduler.tmp && cat /root/scheduler.tmp > $scheduler && rm /root/scheduler.tmp"
}

start() {
  case "$n" in
    07)
      kc apply -f 07-namespace-terminating.yaml
      kc delete namespace s07 --wait=false
      ;;
    13)
      need_home_lab
      echo "Logging in to $worker to break something. Enter your password if it asks."
      ssh -t "$worker" sudo systemctl stop kubelet
      echo "It takes about a minute for the node to show the problem."
      ;;
    14)
      need_control
      sudo sh -c \
        "sed '/- kube-scheduler\$/a\\    - --no-such-flag=true' $scheduler > /root/scheduler.tmp && cat /root/scheduler.tmp > $scheduler && rm /root/scheduler.tmp"
      sudo grep -q -- --no-such-flag "$scheduler" ||
        die "Couldn't change the manifest."
      echo "Waiting for the change to take effect..."
      for _ in $(seq 60); do
        [ -n "$(sudo crictl ps --name kube-scheduler -q)" ] || break
        sleep 2
      done
      kc apply -f 14-pending-no-events.yaml
      ;;
    15)
      kc scale deployment/coredns -n kube-system --replicas=0
      kc apply -f 15-cluster-dns.yaml
      ;;
    *)
      kc apply -f "$n"-*.yaml
      ;;
  esac
  mkdir -p .state
  date +%s > ".state/$n"
  echo
  echo "Started $n: $(title "$n"). The clock is running."
  echo "Read the ticket in README.md, then run: $0 check $n"
}

check() {
  case "$n" in
    01)
      expect "cache is ready" 1 "$(ready s01 cache)"
      expect "a memory limit is still set" yes \
        "$(yesno test -n "$(get s01 deployment/cache '{.spec.template.spec.containers[0].resources.limits.memory}')")"
      ;;
    02)
      expect "all three pods are ready" 3 "$(ready s02 web)"
      expect "the quota still exists" team-quota "$(get s02 resourcequota/team-quota '{.metadata.name}')"
      ;;
    03)
      expect "the claim is bound" Bound "$(get s03 pvc/data '{.status.phase}')"
      expect "the app is ready" 1 "$(ready s03 store)"
      ;;
    04)
      expect "reporter can list pods" yes "$(can_reporter list)"
      expect "reporter can't delete pods" no "$(can_reporter delete)"
      ;;
    05)
      expect "frontend reaches api" yes \
        "$(yesno kc exec -n s05 deploy/frontend -- wget -qO- -T 3 http://api)"
      expect "batch is running" 1 "$(ready s05 batch)"
      expect "batch is still blocked" no \
        "$(yesno kc exec -n s05 deploy/batch -- wget -qO- -T 3 http://api)"
      ;;
    06)
      expect "the budget allows an eviction" yes \
        "$(yesno test "$(get s06 pdb/web '{.status.disruptionsAllowed}')" -ge 1)"
      expect "at least two pods are ready" yes "$(yesno test "$(ready s06 web)" -ge 2)"
      expect "no node is left cordoned" "" "$(kc get nodes -o jsonpath='{.items[*].spec.unschedulable}')"
      ;;
    07)
      kc get namespace default >/dev/null
      expect "the namespace is gone" "" "$(kc get namespace s07 --ignore-not-found -o name)"
      ;;
    08)
      expect "the app is ready" 1 "$(ready s08 slow)"
      expect "the liveness probe is still there" yes \
        "$(yesno test -n "$(get s08 deployment/slow '{.spec.template.spec.containers[0].livenessProbe}')")"
      ;;
    09)
      expect "the app is ready" 1 "$(ready s09 app)"
      expect "the init container is still there" wait-for-cache \
        "$(get s09 deployment/app '{.spec.template.spec.initContainers[0].name}')"
      ;;
    10)
      expect "the app is ready" 1 "$(ready s10 worker)"
      expect "it still refuses to run as root" true \
        "$(get s10 deployment/worker '{.spec.template.spec.securityContext.runAsNonRoot}')"
      ;;
    11)
      expect "all three pods are ready" 3 "$(ready s11 web)"
      expect "the update has finished" 3 "$(get s11 deployment/web '{.status.updatedReplicas}')"
      expect "pods run on more than one node" yes \
        "$(yesno test "$(kc get pods -n s11 -l app=web -o jsonpath='{range .items[*]}{.spec.nodeName}{"\n"}{end}' | sort -u | grep -c .)" -ge 2)"
      ;;
    12)
      expect "frontend reaches orders" yes \
        "$(yesno kc exec -n s12 deploy/frontend -- sh -c 'wget -qO- -T 3 "$ORDERS_URL"')"
      ;;
    13)
      expect "the node is Ready" True \
        "$(kc get node "$worker" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')"
      ;;
    14)
      expect "the scheduler is ready" true \
        "$(get kube-system "pod/kube-scheduler-$control_plane" '{.status.containerStatuses[0].ready}')"
      expect "the app is ready" 2 "$(ready s14 web)"
      ;;
    15)
      expect "CoreDNS is running" yes "$(yesno test "$(ready kube-system coredns)" -ge 1)"
      expect "client resolves a name" yes \
        "$(yesno kc exec -n s15 client -- nslookup kubernetes.default.svc.cluster.local)"
      ;;
  esac

  if [ "$failed" -ne 0 ]; then
    echo
    echo "Not fixed yet. If you've just changed something, give it a minute and check again."
    exit 1
  fi

  if [ -f ".state/$n" ]; then
    minutes=$((($(date +%s) - $(cat ".state/$n") + 59) / 60))
    echo
    echo "Fixed. Row for practice-log.md (fill in the last two columns yourself):"
    echo "| $(date +%Y-%m-%d) | 09, scenario $n | $minutes min |  |  |"
    rm ".state/$n"
  fi
}

clean() {
  case "$n" in
    06)
      for node in $(kc get nodes -o name); do kc uncordon "$node"; done
      ;;
    07)
      if [ -n "$(kc get configmap cleanup-record -n s07 --ignore-not-found -o name)" ]; then
        kc patch configmap cleanup-record -n s07 --type=merge -p '{"metadata":{"finalizers":null}}'
      fi
      ;;
    12) kc delete namespace s12-backend --ignore-not-found ;;
    13)
      need_home_lab
      ssh -t "$worker" sudo systemctl start kubelet
      ;;
    14)
      need_control
      restore_scheduler
      ;;
    15) kc scale deployment/coredns -n kube-system --replicas=2 ;;
  esac
  kc delete namespace "s$n" --ignore-not-found
  rm -f ".state/$n"
  echo "Cleaned up $n."
}

command -v kubectl >/dev/null || die "kubectl is not installed"

action="${1:-}"
case "$action" in
  list)
    sed -n 's/^## \([0-9][0-9]\): /\1  /p' README.md
    exit 0
    ;;
  start | check | clean) ;;
  *) usage ;;
esac

[[ "${2:-}" =~ ^[0-9]{1,2}$ ]] || usage
n=$(printf '%02d' "$((10#$2))")
[ -n "$(title "$n")" ] || die "There's no scenario $n. Try: $0 list"
kc get namespace default >/dev/null || die "Can't reach context '$context'. Are you on the control VM, with the lab running? See ../08-home-lab"

"$action"
