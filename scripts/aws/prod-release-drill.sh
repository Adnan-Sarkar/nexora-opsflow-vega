#!/usr/bin/env bash
# PROD release drills with timings (D5-02). Runs ON the PROD node as root (started by prod-drill.ps1).
# Namespace opsflow-prod. Every action prints UTC timestamps and durations for docs/rollback-record.md.
#   status                                   deployments, strategy, images, revisions, pods
#   release   <deployment> <image> <cause>   zero-downtime rolling update to a new image      (D5-02.1)
#   restart   <deployment> <cause>           rolling re-deploy of the same image (no new image available)
#   scale     <deployment> <replicas>        scale out / in, wait until all Ready, show resource use (D5-02.1)
#   bad-release opsflow-backend              deliberately broken release: DB_HOST points nowhere   (D5-02.2)
#   rollback  <deployment>                   kubectl rollout undo, timed                            (D5-02.2)
#   harden                                   add preStop pause (backend 10 s, frontend 5 s) so a stopping pod
#                                            keeps serving until it is removed from the Service (no 502s)
set -uo pipefail
K="k3s kubectl -n opsflow-prod"
ts()  { date -u '+%Y-%m-%dT%H:%M:%SZ'; }
now() { date +%s; }
need_dep() { [[ "$1" =~ ^opsflow-(backend|frontend)$ ]] || { echo "deployment must be opsflow-backend or opsflow-frontend" >&2; exit 2; }; }
show() { $K get deploy "$1" -o custom-columns='DEPLOYMENT:.metadata.name,READY:.status.readyReplicas,WANTED:.spec.replicas,UPDATED:.status.updatedReplicas,IMAGE:.spec.template.spec.containers[0].image'; }
cause() { $K annotate deploy "$1" kubernetes.io/change-cause="$2" --overwrite >/dev/null; }
timed_rollout() {  # $1 deployment, $2 timeout s ; prints duration, returns rollout status
  local t0 rc; t0=$(now)
  $K rollout status deploy/"$1" --timeout="${2}s"; rc=$?
  echo "  $(ts)  rollout finished rc=$rc after $(( $(now) - t0 )) s"
  return $rc
}

action="${1:-status}"; shift || true
case "$action" in
  status)
    echo "=== PROD status $(ts) ==="
    $K get deploy -o custom-columns='DEPLOYMENT:.metadata.name,READY:.status.readyReplicas,WANTED:.spec.replicas,MAX_SURGE:.spec.strategy.rollingUpdate.maxSurge,MAX_UNAVAILABLE:.spec.strategy.rollingUpdate.maxUnavailable,IMAGE:.spec.template.spec.containers[0].image'
    for d in opsflow-backend opsflow-frontend; do echo "--- $d revisions"; $K rollout history deploy/$d | tail -n 6; done
    $K get pods -o wide
    k3s kubectl top pods -n opsflow-prod 2>/dev/null || true ;;

  release)
    d="$1"; img="$2"; c="${3:-release}"; need_dep "$d"
    echo "=== RELEASE $d -> $img  ($(ts)) ==="; show "$d"
    cause "$d" "$c"; T0=$(now)
    $K set image deploy/"$d" "*=$img"
    timed_rollout "$d" 600; rc=$?
    echo "  RELEASE $d took $(( $(now) - T0 )) s (rc=$rc)"; show "$d"; $K rollout history deploy/"$d" | tail -n 3 ;;

  restart)
    d="$1"; c="${2:-rolling re-deploy}"; need_dep "$d"
    echo "=== ROLLING RE-DEPLOY $d ($(ts)) ==="; show "$d"
    cause "$d" "$c"; T0=$(now)
    $K rollout restart deploy/"$d"
    timed_rollout "$d" 600; rc=$?
    echo "  RE-DEPLOY $d took $(( $(now) - T0 )) s (rc=$rc)"; show "$d" ;;

  scale)
    d="$1"; n="$2"; need_dep "$d"
    [[ "$n" =~ ^[2-6]$ ]] || { echo "replicas must be 2..6 (never below 2 on PROD)" >&2; exit 2; }
    echo "=== SCALE $d to $n ($(ts)) ==="; show "$d"
    T0=$(now); $K scale deploy/"$d" --replicas="$n"
    timed_rollout "$d" 300
    echo "  SCALE $d -> $n took $(( $(now) - T0 )) s"; show "$d"
    sleep 20; k3s kubectl top pods -n opsflow-prod 2>/dev/null; k3s kubectl top nodes 2>/dev/null ;;

  bad-release)
    d="${1:-opsflow-backend}"; [[ "$d" == opsflow-backend ]] || { echo "bad-release is only for opsflow-backend" >&2; exit 2; }
    echo "=== BAD RELEASE (deliberate) $d: DB_HOST -> mysql-does-not-exist.invalid ($(ts)) ==="; show "$d"
    cause "$d" "BAD RELEASE drill D5-02.2: DB_HOST points to a host that does not exist"
    T0=$(now); $K set env deploy/"$d" DB_HOST=mysql-does-not-exist.invalid
    echo "  The new pod cannot reach MySQL -> readiness fails -> it never gets traffic; old pods keep serving (maxUnavailable 0)."
    timed_rollout "$d" 90; rc=$?
    echo "  $(ts)  bad release DETECTED: rollout not complete after $(( $(now) - T0 )) s (rc=$rc)"
    $K get pods -l app="$d" -o wide
    $K describe pods -l app="$d" | grep -E 'Readiness probe failed' | tail -n 3
    echo ">>> Now run:  rollback $d" ;;

  rollback)
    d="$1"; need_dep "$d"
    echo "=== ROLLBACK $d ($(ts)) ==="; $K rollout history deploy/"$d" | tail -n 4
    T0=$(now); $K rollout undo deploy/"$d"
    timed_rollout "$d" 300; rc=$?
    echo "  ROLLBACK $d took $(( $(now) - T0 )) s (rc=$rc)"
    show "$d"
    echo "  DB_HOST override present after rollback? -> $($K get deploy "$d" -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="DB_HOST")].value}' || true) (empty = removed)"
    $K get pods -l app="$d" -o wide ;;

  harden)
    # Old pods got SIGTERM and closed at once while still listed behind the Service -> 502 / timeouts
    # during a rollout. A preStop pause keeps the old pod serving until kube-proxy/Traefik stop sending
    # to it; same change is committed in k8s/prod/05 + 07 (lifecycle.preStop.sleep, Kubernetes >= 1.30).
    echo "=== HARDEN: preStop pause on backend (10 s) and frontend (5 s) ($(ts)) ==="
    T0=$(now)
    cause opsflow-backend "D5-02 harden: preStop sleep 10s (graceful removal from Service)"
    $K patch deploy opsflow-backend --type=json -p '[{"op":"add","path":"/spec/template/spec/containers/0/lifecycle","value":{"preStop":{"sleep":{"seconds":10}}}}]'
    cause opsflow-frontend "D5-02 harden: preStop sleep 5s (graceful removal from Service)"
    $K patch deploy opsflow-frontend --type=json -p '[{"op":"add","path":"/spec/template/spec/containers/0/lifecycle","value":{"preStop":{"sleep":{"seconds":5}}}}]'
    timed_rollout opsflow-backend 300; timed_rollout opsflow-frontend 300
    echo "  HARDEN took $(( $(now) - T0 )) s"
    for d in opsflow-backend opsflow-frontend; do
      echo "  $d preStop: $($K get deploy $d -o jsonpath='{.spec.template.spec.containers[0].lifecycle.preStop}') grace: $($K get deploy $d -o jsonpath='{.spec.template.spec.terminationGracePeriodSeconds}')s"
    done ;;

  *) echo "unknown action: $action" >&2; exit 2 ;;
esac
