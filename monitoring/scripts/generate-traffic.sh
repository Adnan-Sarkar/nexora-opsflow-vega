#!/usr/bin/env bash
# Real API traffic for the dashboard comparison (D5-01.1): read-only GET calls to OpsFlow in DEV and PROD,
# through the same path a user takes (frontend nginx -> backend). Nothing is written to either database.
# Run INSIDE the DEV VM (on the office network, so PROD port 80 is allowed):
#   bash /opsflow/monitoring/scripts/generate-traffic.sh            # 10 minutes
#   MINUTES=3 bash /opsflow/monitoring/scripts/generate-traffic.sh
set -uo pipefail
MINUTES="${MINUTES:-10}"
if [[ -r /etc/rancher/k3s/k3s.yaml ]]; then export KUBECONFIG=/etc/rancher/k3s/k3s.yaml; fi
# DEV frontend Service is ClusterIP-only (not exposed on the host-only address), so call it by its cluster IP
DEV="${DEV_URL:-http://$(kubectl -n opsflow-dev get svc opsflow-frontend -o jsonpath='{.spec.clusterIP}')}"
PROD="${PROD_URL:-http://3.19.44.99}"
PATHS=(/api/version /api/products /api/orders /api/dashboard)
end=$(( $(date +%s) + MINUTES * 60 ))
declare -A ok=( [dev]=0 [prod]=0 ) fail=( [dev]=0 [prod]=0 )
echo ">>> Sending read-only traffic to DEV ($DEV) and PROD ($PROD) for $MINUTES min - Ctrl+C to stop"
while (( $(date +%s) < end )); do
  for p in "${PATHS[@]}"; do
    for env in dev prod; do
      base=$DEV; [[ $env == prod ]] && base=$PROD
      code=$(curl -s -o /dev/null -m 5 -w '%{http_code}' "$base$p" || echo 000)
      if [[ $code == 2* ]]; then ok[$env]=$(( ok[$env] + 1 )); else fail[$env]=$(( fail[$env] + 1 )); fi
    done
  done
  printf '\r    dev ok=%d fail=%d | prod ok=%d fail=%d ' "${ok[dev]}" "${fail[dev]}" "${ok[prod]}" "${fail[prod]}"
  sleep 1
done
echo; echo ">>> Done. Wait ~1 minute, then open Grafana: the dev and prod lines show this traffic."
