#!/usr/bin/env bash
# Deploy the OpsFlow backend + frontend to the DEV K3s cluster (namespace opsflow-dev).
# Redmine D2-02.2. Run INSIDE the DEV VM:   bash /opsflow/dev-vm/scripts/deploy-app.sh [TAG]
#   TAG  image tag to deploy (default: the tag written in the manifests).
# Prerequisites: images built + imported (scripts/build-images.sh) and MySQL deployed
# (dev-vm/scripts/deploy-mysql.sh, which also creates the namespace, ConfigMap and Secret).
set -euo pipefail
# Use whichever kubeconfig this user can read (root: K3s file; vagrant user: ~/.kube/config).
if [[ -r /etc/rancher/k3s/k3s.yaml ]]; then export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
elif [[ -r "$HOME/.kube/config" ]]; then export KUBECONFIG="$HOME/.kube/config"
else echo "ERROR: no readable kubeconfig (run as the vagrant user or with sudo)" >&2; exit 1; fi
NS=opsflow-dev
cd /opsflow
log() { echo ">>> [$(date '+%H:%M:%S')] $*"; }

for obj in namespace/$NS; do kubectl get "$obj" >/dev/null; done
kubectl -n "$NS" get configmap opsflow-backend-config >/dev/null \
  || { echo "ERROR: ConfigMap opsflow-backend-config missing - run deploy-mysql.sh first" >&2; exit 1; }
kubectl -n "$NS" get secret mysql-credentials >/dev/null \
  || { echo "ERROR: Secret mysql-credentials missing - run deploy-mysql.sh first" >&2; exit 1; }

log "Applying backend + frontend Deployments and Services"
kubectl apply -f k8s/dev/05-backend-deployment.yaml \
              -f k8s/dev/06-backend-service.yaml \
              -f k8s/dev/07-frontend-deployment.yaml \
              -f k8s/dev/08-frontend-service.yaml

if [[ -n "${1:-}" ]]; then
  TAG="$1"
  log "Setting image tag ${TAG}"
  images="$(sudo k3s ctr -n k8s.io images ls -q)"   # list once; piping into grep -q breaks under pipefail
  for c in backend frontend; do
    if ! grep -q "opsflow-vega-${c}:${TAG}$" <<< "$images"; then
      echo "ERROR: opsflow-vega-${c}:${TAG} is not in K3s - run scripts/build-images.sh first" >&2; exit 1
    fi
  done
  kubectl -n "$NS" set image deployment/opsflow-backend  backend=opsflow-vega-backend:"$TAG"
  kubectl -n "$NS" set image deployment/opsflow-frontend frontend=opsflow-vega-frontend:"$TAG"
fi

log "Waiting for rollouts (backend becomes Ready only when MySQL is reachable)"
kubectl -n "$NS" rollout status deployment/opsflow-backend  --timeout=300s
kubectl -n "$NS" rollout status deployment/opsflow-frontend --timeout=180s

kubectl -n "$NS" get deploy,svc,pods -o wide
log "Done. Evidence: bash /opsflow/scripts/verify-dev-k8s.sh"
