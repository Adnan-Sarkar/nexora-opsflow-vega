#!/usr/bin/env bash
set -euo pipefail

export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
cd /opsflow

echo "==> Applying opsflow-dev namespace and backend ConfigMap..."
kubectl apply -f k8s/dev/00-namespace.yaml
kubectl apply -f k8s/dev/02-backend-configmap.yaml

if ! kubectl get secret mysql-credentials -n opsflow-dev >/dev/null 2>&1; then
  echo "==> Generating imperative mysql-credentials Secret..."
  ROOT_PW=$(openssl rand -base64 18)
  APP_PW=$(openssl rand -base64 18)

  kubectl create secret generic mysql-credentials \
    -n opsflow-dev \
    --from-literal=MYSQL_ROOT_PASSWORD="$ROOT_PW" \
    --from-literal=MYSQL_DATABASE="opsflow" \
    --from-literal=MYSQL_USER="opsflow_app" \
    --from-literal=MYSQL_PASSWORD="$APP_PW" \
    --from-literal=DB_USER="opsflow_app" \
    --from-literal=DB_PASSWORD="$APP_PW"

  unset ROOT_PW APP_PW
else
  echo "==> mysql-credentials Secret already exists; preserving existing credentials."
fi

echo "==> Creating/updating mysql-init-sql ConfigMap from database/*.sql..."
kubectl create configmap mysql-init-sql \
  -n opsflow-dev \
  --from-file=01_schema.sql=database/01_schema.sql \
  --from-file=02_seed.sql=database/02_seed.sql \
  --dry-run=client -o yaml | kubectl apply -f -

echo "==> Applying MySQL headless Service and StatefulSet..."
kubectl apply -f k8s/dev/03-mysql-service.yaml
kubectl apply -f k8s/dev/04-mysql-statefulset.yaml

echo "==> Waiting for MySQL StatefulSet rollout..."
kubectl rollout status statefulset/mysql -n opsflow-dev --timeout=900s
echo "==> MySQL 8.4 is ready in namespace opsflow-dev."
