#!/usr/bin/env bash
# Availability alert test with timestamps (D5-01.2): takes OpsFlow DOWN in DEV on purpose (backend scaled
# to 0), records when the OpsFlowDown alert goes pending -> firing, restores the backend, and records when
# the alert resolves. DEV only - PROD is not touched. The backend is ALWAYS restored, even on Ctrl+C.
# Run INSIDE the DEV VM:   bash /opsflow/monitoring/scripts/alert-test.sh
# Log: /opsflow/d5-01-alert-test-<time>.log  (*.log is git-ignored - attach it to Redmine)
set -uo pipefail
if [[ -r /etc/rancher/k3s/k3s.yaml ]]; then export KUBECONFIG=/etc/rancher/k3s/k3s.yaml; fi
PROM="${PROM:-http://127.0.0.1:30090}"
NS=opsflow-dev; DEP=opsflow-backend; ENVL=dev
LOG="/opsflow/d5-01-alert-test-$(date +%Y%m%d-%H%M).log"
exec > >(tee -a "$LOG") 2>&1

ts()  { date -u '+%Y-%m-%dT%H:%M:%SZ'; }
now() { date +%s; }
state() {  # inactive | pending | firing  for OpsFlowDown{env=dev}
  curl -s "$PROM/api/v1/alerts" | python3 -c '
import json,sys
a=[x for x in json.load(sys.stdin)["data"]["alerts"] if x["labels"].get("alertname")=="OpsFlowDown" and x["labels"].get("env")==sys.argv[1]]
print(a[0]["state"] if a else "inactive")' "$ENVL"
}
wait_for() {  # $1 = wanted state, $2 = timeout s
  local want=$1 limit=$2 t0 s last=""; t0=$(now)
  while :; do
    s=$(state)
    [[ "$s" != "$last" ]] && { echo "  $(ts)  alert state: $s"; last=$s; }
    [[ "$s" == "$want" ]] && return 0
    (( $(now) - t0 > limit )) && { echo "  $(ts)  TIMEOUT waiting for $want"; return 1; }
    sleep 5
  done
}

REPLICAS=$(kubectl -n $NS get deploy $DEP -o jsonpath='{.spec.replicas}')
restore() { kubectl -n $NS scale deploy/$DEP --replicas="$REPLICAS" >/dev/null 2>&1; }
trap restore EXIT INT TERM

echo "=== D5-01.2 availability alert test - $(ts) ==="
echo "Rule: OpsFlowDown (monitoring/dev/23-prometheus-rules.yaml), for: 1m, evaluated every 30 s"
echo "Prometheus: $PROM   Target: $NS/$DEP (replicas before test: $REPLICAS)"
echo
echo "0) Starting state"
[[ $(state) == inactive ]] || { echo "  Alert is already active - fix that first (is OpsFlow DEV running?)"; exit 1; }
kubectl -n $NS get deploy $DEP

echo; echo "1) Take OpsFlow DOWN in DEV - $(ts)"
T_DOWN=$(now); kubectl -n $NS scale deploy/$DEP --replicas=0
wait_for pending 300 && T_PEND=$(now)
wait_for firing 300  && T_FIRE=$(now)
curl -s "$PROM/api/v1/alerts" | python3 -c '
import json,sys
for a in json.load(sys.stdin)["data"]["alerts"]:
    if a["labels"].get("alertname")=="OpsFlowDown": print("  firing alert:", a["labels"], "activeAt", a.get("activeAt"))'

echo; echo "2) Restore OpsFlow in DEV - $(ts)"
T_UP=$(now); kubectl -n $NS scale deploy/$DEP --replicas="$REPLICAS"
kubectl -n $NS rollout status deploy/$DEP --timeout=600s
T_READY=$(now); echo "  $(ts)  backend Ready again"
wait_for inactive 300 && T_RES=$(now)

echo; echo "=== Result ==="
printf '  %-38s %s\n' "OpsFlow taken down (UTC)"            "$(date -u -d @$T_DOWN '+%H:%M:%S')"
printf '  %-38s %s  (+%ss)\n' "Alert pending"               "$(date -u -d @${T_PEND:-0} '+%H:%M:%S')" "$(( ${T_PEND:-0} - T_DOWN ))"
printf '  %-38s %s  (+%ss)\n' "Alert FIRING"                "$(date -u -d @${T_FIRE:-0} '+%H:%M:%S')" "$(( ${T_FIRE:-0} - T_DOWN ))"
printf '  %-38s %s\n' "Restore started"                     "$(date -u -d @$T_UP '+%H:%M:%S')"
printf '  %-38s %s  (+%ss)\n' "Backend Ready"               "$(date -u -d @$T_READY '+%H:%M:%S')" "$(( T_READY - T_UP ))"
printf '  %-38s %s  (+%ss after restore)\n' "Alert RESOLVED" "$(date -u -d @${T_RES:-0} '+%H:%M:%S')" "$(( ${T_RES:-0} - T_UP ))"
if [[ -n "${T_FIRE:-}" && -n "${T_RES:-}" ]]; then echo "  RESULT: PASS - alert fired and resolved"; else echo "  RESULT: FAIL - see above"; fi
echo "Saved: $LOG"
