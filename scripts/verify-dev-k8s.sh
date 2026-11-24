#!/usr/bin/env bash
# Evidence for Redmine D2-02.2: workloads Ready, probes/requests/limits set, non-root,
# Services route correctly inside the cluster. Run INSIDE the DEV VM:
#   bash /opsflow/scripts/verify-dev-k8s.sh
set -uo pipefail
# Use whichever kubeconfig this user can read (root: K3s file; vagrant user: ~/.kube/config).
if [[ -r /etc/rancher/k3s/k3s.yaml ]]; then export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
elif [[ -r "$HOME/.kube/config" ]]; then export KUBECONFIG="$HOME/.kube/config"
else echo "ERROR: no readable kubeconfig (run as the vagrant user or with sudo)" >&2; exit 1; fi
NS=opsflow-dev
LOG="/opsflow/k8s-evidence-$(date +%Y%m%d-%H%M).log"     # *.log is git-ignored
exec > >(tee "$LOG") 2>&1
echo "===== D2-02.2 DEV Kubernetes evidence  $(date '+%Y-%m-%d %H:%M:%S %Z') ====="

echo; echo "--- 1. Deployments, Services, Pods ---"
kubectl -n "$NS" get deploy,svc,pods -o wide

echo; echo "--- 2. Images, probes, requests/limits per container ---"
for d in opsflow-backend opsflow-frontend; do
  kubectl -n "$NS" get deploy "$d" -o jsonpath='{range .spec.template.spec.containers[*]}{"\n"}{.name}{"\n  image:      "}{.image}{"  pull="}{.imagePullPolicy}{"\n  requests:   "}{.resources.requests}{"\n  limits:     "}{.resources.limits}{"\n  startup:    "}{.startupProbe.httpGet.path}{"\n  liveness:   "}{.livenessProbe.httpGet.path}{"\n  readiness:  "}{.readinessProbe.httpGet.path}{"\n"}{end}'
done

echo; echo "--- 3. Running as non-root ---"
kubectl -n "$NS" exec deploy/opsflow-backend  -- id
kubectl -n "$NS" exec deploy/opsflow-frontend -- id

echo; echo "--- 4. Labels (app / team / env) ---"
kubectl -n "$NS" get pods -L app,team,env

echo; echo "--- 5. Service endpoints ---"
kubectl -n "$NS" get endpoints opsflow-backend opsflow-frontend

echo; echo "--- 6. Requests through the Services (from the node) ---"
BE=$(kubectl -n "$NS" get svc opsflow-backend  -o jsonpath='{.spec.clusterIP}')
FE=$(kubectl -n "$NS" get svc opsflow-frontend -o jsonpath='{.spec.clusterIP}')
for url in "http://$BE:8080/health/live" "http://$BE:8080/health/ready" "http://$BE:8080/api/version" \
           "http://$FE/healthz" "http://$FE/" "http://$FE/api/version" "http://$FE/api/products?limit=2" "http://$FE/metrics"; do
  code=$(curl -s -m 5 -o /tmp/k8s-body -w '%{http_code}' "$url")
  printf "%-45s -> HTTP %s  %s\n" "$url" "$code" "$(head -c 90 /tmp/k8s-body | tr -d '\r' | tr '\n' ' ')"
done

echo; echo "--- 7. Restarts and recent events ---"
kubectl -n "$NS" get pods -o custom-columns=POD:.metadata.name,READY:.status.containerStatuses[0].ready,RESTARTS:.status.containerStatuses[0].restartCount
kubectl -n "$NS" get events --sort-by=.lastTimestamp | tail -8

echo; echo "Evidence saved to ${LOG}"
