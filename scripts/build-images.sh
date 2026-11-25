#!/usr/bin/env bash
# Build both OpsFlow images, tag them with the Git commit, and import them into K3s.
# Redmine D2-01.3. Run INSIDE the DEV VM:   bash /opsflow/scripts/build-images.sh
#   TAG=<tag>       override the tag (default: short commit SHA, "-dirty" if uncommitted changes)
#   NO_IMPORT=1     build only, do not import into K3s
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEAM="vega"
log() { echo ">>> [$(date '+%H:%M:%S')] $*"; }

# The repo is a Windows checkout mounted into the VM: tell git it is safe to read.
git config --global --add safe.directory "$REPO_ROOT" >/dev/null 2>&1 || true

GIT_SHA="$(git -C "$REPO_ROOT" rev-parse --short=7 HEAD)"
DIRTY=""
if ! git -C "$REPO_ROOT" diff --quiet HEAD -- backend frontend; then DIRTY="-dirty"; fi
TAG="${TAG:-${GIT_SHA}${DIRTY}}"
APP_VERSION="$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' "$REPO_ROOT/backend/package.json" | head -1)"
BUILD_DATE="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

[[ -n "$DIRTY" ]] && log "WARNING: uncommitted changes in backend/ or frontend/ - tag marked -dirty (do not deploy it)"
log "Building tag ${TAG}  (commit ${GIT_SHA}, app version ${APP_VERSION})"

for component in backend frontend; do
  image="opsflow-${TEAM}-${component}:${TAG}"
  version_image="opsflow-${TEAM}-${component}:${APP_VERSION}-${GIT_SHA}"
  log "docker build ${image} (also tagged ${version_image})"
  docker build --pull \
    --build-arg APP_VERSION="$APP_VERSION" \
    --build-arg GIT_SHA="$GIT_SHA" \
    --build-arg BUILD_DATE="$BUILD_DATE" \
    -t "$image" \
    -t "$version_image" \
    "$REPO_ROOT/$component"

  if [[ "${NO_IMPORT:-0}" != "1" ]]; then
    log "Importing ${image} and ${version_image} into K3s containerd (namespace k8s.io)"
    docker save "$image" "$version_image" | sudo k3s ctr -n k8s.io images import -
  fi
done

log "Done. Images:"
docker images --filter "reference=opsflow-${TEAM}-*" --format 'table {{.Repository}}:{{.Tag}}\t{{.Size}}\t{{.CreatedSince}}'
[[ "${NO_IMPORT:-0}" != "1" ]] && sudo k3s ctr -n k8s.io images ls -q | grep "opsflow-${TEAM}" || true
echo
echo "Use in Kubernetes manifests:  image: opsflow-${TEAM}-backend:${TAG}  /  opsflow-${TEAM}-frontend:${TAG}"
echo "                              imagePullPolicy: IfNotPresent   (images are local, not in a registry)"
