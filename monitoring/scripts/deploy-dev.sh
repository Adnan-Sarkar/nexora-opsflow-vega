#!/usr/bin/env bash
# Deploy the team monitoring platform (Prometheus, Grafana, kube-state-metrics) into the DEV
# K3s cluster, namespace "monitoring". Idempotent - run again after any change.
# Run INSIDE the DEV VM:   bash /opsflow/monitoring/scripts/deploy-dev.sh      Redmine D4-04.1
set -euo pipefail
if [[ -r /etc/rancher/k3s/k3s.yaml ]]; then export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
elif [[ -r "$HOME/.kube/config" ]]; then export KUBECONFIG="$HOME/.kube/config"
else echo "ERROR: no readable kubeconfig (run as the vagrant user or with sudo)" >&2; exit 1; fi
MON="$(cd "$(dirname "$0")/.." && pwd)"
SEC="$MON/.secrets"
NS=monitoring
log() { echo ">>> [$(date '+%H:%M:%S')] $*"; }

for f in prod-tls.crt prod-scrape-password grafana-admin-password; do
  [[ -s "$SEC/$f" ]] || { echo "ERROR: $SEC/$f missing - run make-secrets.sh first" >&2; exit 1; }
done

log "Namespace"
kubectl apply -f "$MON/dev/00-namespace.yaml"

log "Secrets (from monitoring/.secrets, not stored in Git)"
kubectl -n "$NS" create secret generic prometheus-prod-scrape \
  --from-file=ca.crt="$SEC/prod-tls.crt" --from-file=password="$SEC/prod-scrape-password" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$NS" create secret generic grafana-admin \
  --from-literal=admin-user=admin --from-file=admin-password="$SEC/grafana-admin-password" \
  --dry-run=client -o yaml | kubectl apply -f -

log "kube-state-metrics, node-exporter, Prometheus, Grafana"
kubectl apply -f "$MON/dev/"

log "Restarting Prometheus and Grafana to load the current config and secrets"
kubectl -n "$NS" rollout restart deployment/prometheus deployment/grafana
for d in kube-state-metrics prometheus grafana; do
  kubectl -n "$NS" rollout status deployment/$d --timeout=300s
done
kubectl -n "$NS" rollout status daemonset/node-exporter --timeout=300s

kubectl -n "$NS" get pods,svc,pvc -o wide
cat <<MSG

>>> Done.
    Prometheus targets : http://192.168.56.10:30090/targets
    Grafana            : http://192.168.56.10:30300   (user admin, password in monitoring/.secrets/grafana-admin-password)
    Check              : bash /opsflow/monitoring/scripts/check-targets.sh
MSG
