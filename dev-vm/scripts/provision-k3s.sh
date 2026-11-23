#!/usr/bin/env bash
# DEV VM provisioning: single-node K3s (Handbook 3.2, DR-1, Redmine D1-05)
# Runs as root via the Vagrant shell provisioner. Safe to run more than once.
set -euo pipefail

NODE_IP="${NODE_IP:?NODE_IP is not set}"
K3S_VERSION="${K3S_VERSION:-}"
export DEBIAN_FRONTEND=noninteractive

log() { echo ">>> [$(date '+%H:%M:%S')] $*"; }

# The bento box already ships curl + CA certificates; apt is only a fallback.
# (Some networks refuse the Ubuntu archive mirror, which would otherwise stop provisioning.)
if command -v curl >/dev/null 2>&1; then
  log "curl already present - skipping apt"
else
  log "Installing curl (waits for any first-boot apt lock)"
  apt-get -o DPkg::Lock::Timeout=300 update -y || log "WARNING: apt update had errors - continuing"
  apt-get -o DPkg::Lock::Timeout=300 install -y curl ca-certificates
fi

if systemctl is-active --quiet k3s; then
  log "K3s already running - skipping install"
else
  if [[ -n "${K3S_VERSION}" ]]; then
    log "Installing K3s ${K3S_VERSION} (pinned)"
    curl -sfL https://get.k3s.io | \
      INSTALL_K3S_VERSION="${K3S_VERSION}" \
      INSTALL_K3S_EXEC="server --node-ip=${NODE_IP}" sh -
  else
    log "Installing K3s from the stable channel (pin the version after this run)"
    curl -sfL https://get.k3s.io | \
      INSTALL_K3S_CHANNEL=stable \
      INSTALL_K3S_EXEC="server --node-ip=${NODE_IP}" sh -
  fi
fi

log "kubeconfig for the vagrant user (kept inside the VM, never committed)"
install -d -m 700 -o vagrant -g vagrant /home/vagrant/.kube
install -m 600 -o vagrant -g vagrant /etc/rancher/k3s/k3s.yaml /home/vagrant/.kube/config
grep -q '^KUBECONFIG=' /etc/environment || \
  echo 'KUBECONFIG=/home/vagrant/.kube/config' >> /etc/environment

log "Waiting for the node to be Ready (max 5 min)"
for _ in $(seq 1 60); do
  if k3s kubectl get nodes --no-headers 2>/dev/null | awk '{print $2}' | grep -qx 'Ready'; then
    break
  fi
  sleep 5
done

k3s kubectl get nodes -o wide
if ! k3s kubectl get nodes --no-headers | awk '{print $2}' | grep -qx 'Ready'; then
  echo "ERROR: K3s node is NOT Ready" >&2
  exit 1
fi

log "K3s service enabled on boot: $(systemctl is-enabled k3s)"
log "DEV VM ready - $(k3s --version | head -1)"