#!/usr/bin/env bash
# Runs ON THE PROD NODE (as root), started by deploy-prod.ps1 from the laptop.  Redmine D4-04.2
#   $1 = upload directory with the manifests (*.yaml) and secrets/ (removed afterwards)
set -euo pipefail
UP="${1:?upload directory}"
K="k3s kubectl"
NS=monitoring
trap 'rm -rf "$UP"' EXIT          # the uploaded key and hash never stay on disk

$K apply -f "$UP/00-namespace.yaml"
$K -n "$NS" create secret generic prometheus-collector-web \
  --from-file=tls.crt="$UP/secrets/prod-tls.crt" \
  --from-file=tls.key="$UP/secrets/prod-tls.key" \
  --from-file=web-config.yml="$UP/secrets/prod-web-config.yml" \
  --dry-run=client -o yaml | $K apply -f -
$K apply -f "$UP/10-kube-state-metrics.yaml" -f "$UP/11-node-exporter.yaml" -f "$UP/20-prometheus-collector.yaml"
$K -n "$NS" rollout restart deployment/prometheus-collector
$K -n "$NS" rollout status deployment/kube-state-metrics --timeout=300s
$K -n "$NS" rollout status daemonset/node-exporter --timeout=300s
$K -n "$NS" rollout status deployment/prometheus-collector --timeout=300s
$K -n "$NS" get pods,svc -o wide
echo ">>> Local check (TLS + auth required; no password = 401). Waiting for Prometheus to listen..."
code=000
for i in $(seq 1 24); do
  code=$(curl -sk -o /dev/null -w "%{http_code}" "https://127.0.0.1:30909/federate" || true)
  [[ "$code" == "401" ]] && break
  sleep 5
done
echo "  https://127.0.0.1:30909/federate without password -> HTTP $code"
[[ "$code" == "401" ]] || { echo "ERROR: expected 401 - check: k3s kubectl -n $NS logs deploy/prometheus-collector" >&2; exit 1; }
