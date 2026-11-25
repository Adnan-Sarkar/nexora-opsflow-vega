#!/usr/bin/env bash
# Read-only checks on the PROD node (run with sudo over SSH by prod-node-check.ps1). Redmine D3-04
echo "== PROD node check $(date -Is)"
echo "== host"; hostname; uptime; grep PRETTY /etc/os-release
echo "== boot history (last 5)"; last -x reboot | head -5
echo "== k3s service"; systemctl is-enabled k3s; systemctl is-active k3s
echo "== nodes"; k3s kubectl get nodes -o wide
echo "== system pods"; k3s kubectl get pods -A
echo "== memory (MiB)"; free -m
echo "== disk"; df -h /
echo "== node usage"; k3s kubectl top node 2>/dev/null || echo "metrics not ready yet"
echo "== bootstrap log tail"; tail -5 /var/log/nexora-bootstrap.log
