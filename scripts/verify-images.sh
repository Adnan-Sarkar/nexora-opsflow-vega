#!/usr/bin/env bash
# Evidence for Redmine D2-01: image sizes, run-as user, no secrets, containers start and answer.
# Run INSIDE the DEV VM after build-images.sh:   bash /opsflow/scripts/verify-images.sh [TAG]
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
git config --global --add safe.directory "$REPO_ROOT" >/dev/null 2>&1 || true
TAG="${1:-$(git -C "$REPO_ROOT" rev-parse --short=7 HEAD)}"
BE="opsflow-vega-backend:${TAG}"
FE="opsflow-vega-frontend:${TAG}"
NET="opsflow-verify"
LOG="$REPO_ROOT/image-evidence-${TAG}-$(date +%Y%m%d-%H%M).log"   # *.log is git-ignored

exec > >(tee "$LOG") 2>&1
echo "===== D2-01 image evidence  $(date '+%Y-%m-%d %H:%M:%S %Z')  tag=${TAG} ====="

echo; echo "--- 1. Image size and configured user ---"
printf "%-38s %10s  %-10s %s\n" IMAGE SIZE USER "RUNS AS (id)"
for img in "$BE" "$FE"; do
  size=$(docker image inspect -f '{{.Size}}' "$img" | awk '{printf "%.1f MB", $1/1000/1000}')
  user=$(docker image inspect -f '{{.Config.User}}' "$img")
  runas=$(docker run --rm --entrypoint id "$img")
  printf "%-38s %10s  %-10s %s\n" "$img" "$size" "${user:-root!}" "$runas"
done

echo; echo "--- 2. Labels (traceability to the commit) ---"
for img in "$BE" "$FE"; do
  docker image inspect -f '{{index .Config.Labels "org.opencontainers.image.title"}} revision={{index .Config.Labels "org.opencontainers.image.revision"}} version={{index .Config.Labels "org.opencontainers.image.version"}} created={{index .Config.Labels "org.opencontainers.image.created"}}' "$img"
done

echo; echo "--- 3. No secrets / dev files baked in ---"
docker run --rm --entrypoint sh "$BE" -c 'ls -la /app; echo "env files:"; find /app \( -name ".env" -o -name ".env.*" -o -name "*.pem" -o -name "*.key" \) 2>/dev/null; echo "(none listed above = clean)"; echo "npm present? $(command -v npm || echo no)"'
docker run --rm --entrypoint sh "$FE" -c 'ls /usr/share/nginx/html; echo "node present? $(command -v node || echo no)"'

echo; echo "--- 4. Containers start and answer (backend has no DB here: ready=503 is expected) ---"
docker network create "$NET" >/dev/null 2>&1 || true
docker rm -f verify-backend verify-frontend >/dev/null 2>&1 || true
docker run -d --name verify-backend --network "$NET" --network-alias opsflow-backend "$BE" >/dev/null
docker run -d --name verify-frontend --network "$NET" -p 18080:8080 "$FE" >/dev/null
sleep 5
for path in /healthz / /api/version /health/live /health/ready /metrics; do
  code=$(curl -s -o /tmp/verify-body -w '%{http_code}' "http://127.0.0.1:18080${path}")
    printf "frontend %-14s -> HTTP %s  %s\n" "$path" "$code" "$(head -c 80 /tmp/verify-body | tr -d '\r' | tr '\n' ' ')"
done
echo "backend logs:";  docker logs verify-backend 2>&1 | head -3
echo "frontend logs:"; docker logs verify-frontend 2>&1 | grep -v "^/docker-entrypoint" | head -3
docker rm -f verify-backend verify-frontend >/dev/null
docker network rm "$NET" >/dev/null

echo; echo "--- 5. Images available to K3s (containerd k8s.io namespace) ---"
sudo k3s ctr -n k8s.io images ls | awk 'NR==1 || /opsflow-vega/ {print $1, $4, $5}'

echo; echo "Evidence saved to ${LOG}"
