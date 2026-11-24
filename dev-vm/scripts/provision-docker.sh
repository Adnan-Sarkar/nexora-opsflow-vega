#!/usr/bin/env bash
# DEV VM provisioning: Docker Engine for building images (Redmine D2-01; reused by Jenkins in D2-04).
# K3s keeps its own containerd (/run/k3s/containerd); Docker runs beside it and built images are
# imported into K3s with `k3s ctr images import`. Runs as root via Vagrant. Safe to run more than once.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
log() { echo ">>> [$(date '+%H:%M:%S')] $*"; }

if command -v docker >/dev/null 2>&1 && systemctl is-active --quiet docker; then
  log "Docker already installed and running - skipping install"
else
  log "Adding Docker's official apt repository"
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  # shellcheck disable=SC1091
  . /etc/os-release
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" \
    > /etc/apt/sources.list.d/docker.list

  log "Installing Docker Engine + buildx (waits for any apt lock)"
  apt-get -o DPkg::Lock::Timeout=300 update -y || log "WARNING: apt update reported errors - trying install anyway"
  apt-get -o DPkg::Lock::Timeout=300 install -y --no-install-recommends \
    docker-ce docker-ce-cli containerd.io docker-buildx-plugin git
fi

systemctl enable --now docker
# Let the vagrant user run docker without sudo (takes effect on the next `vagrant ssh` login).
usermod -aG docker vagrant

log "Docker ready: $(docker version --format 'client {{.Client.Version}} / server {{.Server.Version}}')"
docker buildx version || true
