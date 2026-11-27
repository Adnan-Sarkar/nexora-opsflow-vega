#!/usr/bin/env bash
set -euo pipefail

export KUBECONFIG=/etc/rancher/k3s/k3s.yaml

echo "==> [D4-01.1] Applying opsflow-prod namespace and backend ConfigMap..."
kubectl apply -f k8s/prod/00-namespace.yaml
kubectl apply -f k8s/prod/02-backend-configmap.yaml

IMDS_TOKEN=$(curl -sf -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 60")
PUBLIC_IP=$(curl -sf -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" http://169.254.169.254/latest/meta-data/public-ipv4)
if [ -z "$PUBLIC_IP" ]; then
  echo "ERROR: Could not retrieve public IPv4 from IMDSv2; aborting before backend rollout." >&2
  exit 1
fi
echo "==> Setting CORS_ORIGINS=http://${PUBLIC_IP} in backend ConfigMap..."
kubectl patch configmap opsflow-backend-config -n opsflow-prod --type merge -p "{\"data\":{\"CORS_ORIGINS\":\"http://${PUBLIC_IP}\"}}"

if ! kubectl get secret mysql-credentials -n opsflow-prod >/dev/null 2>&1; then
  echo "==> [D4-01.1] Generating unique PROD mysql-credentials Secret..."
  ROOT_PW=$(openssl rand -base64 20)
  APP_PW=$(openssl rand -base64 20)

  kubectl create secret generic mysql-credentials \
    -n opsflow-prod \
    --from-literal=MYSQL_ROOT_PASSWORD="$ROOT_PW" \
    --from-literal=MYSQL_DATABASE="opsflow" \
    --from-literal=MYSQL_USER="opsflow_app" \
    --from-literal=MYSQL_PASSWORD="$APP_PW" \
    --from-literal=DB_USER="opsflow_app" \
    --from-literal=DB_PASSWORD="$APP_PW"

  unset ROOT_PW APP_PW
else
  echo "==> mysql-credentials Secret already exists in opsflow-prod; preserving credentials."
fi

echo "==> [D4-01.2] Creating/updating mysql-init-sql ConfigMap from database/*.sql..."
kubectl create configmap mysql-init-sql \
  -n opsflow-prod \
  --from-file=01_schema.sql=database/01_schema.sql \
  --from-file=02_seed.sql=database/02_seed.sql \
  --dry-run=client -o yaml | kubectl apply -f -

echo "==> [D4-01.2] Applying MySQL headless Service and EBS-backed StatefulSet..."
kubectl apply -f k8s/prod/03-mysql-service.yaml
kubectl apply -f k8s/prod/04-mysql-statefulset.yaml
kubectl rollout status statefulset/mysql -n opsflow-prod --timeout=600s

echo "==> [D4-01.3] Applying 2-replica Backend, Frontend, Services, and Ingress..."
kubectl apply -f k8s/prod/05-backend-deployment.yaml
kubectl apply -f k8s/prod/06-backend-service.yaml
kubectl apply -f k8s/prod/07-frontend-deployment.yaml
kubectl apply -f k8s/prod/08-frontend-service.yaml
kubectl apply -f k8s/prod/09-frontend-ingress.yaml
kubectl apply -f k8s/prod/10-jenkins-deployer-rbac.yaml
kubectl apply -f k8s/prod/11-mysql-backup-cronjob.yaml

kubectl rollout status deployment/opsflow-backend -n opsflow-prod --timeout=300s
kubectl rollout status deployment/opsflow-frontend -n opsflow-prod --timeout=300s

echo "==> PROD deployment complete:"
kubectl get all,pvc,ingress -n opsflow-prod -o wide
