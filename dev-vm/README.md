# DEV VM — Nexora OpsFlow (Team T06 Vega)

A single Ubuntu VM with a single-node **K3s** cluster, built entirely from code (Handbook §3.2, Redmine D1-05). `vagrant destroy` followed by `vagrant up` rebuilds it with no manual steps.

| Item | Value |
|---|---|
| Box | `bento/ubuntu-24.04` (VirtualBox) |
| Size | 4 vCPU / 8 GB RAM (Handbook §3.2 recommendation; reason in DR-1) |
| Network | VirtualBox host-only, VM IP `192.168.56.10` (reachable from this laptop only) |
| Kubernetes | K3s single node, systemd service (starts on boot) — choice in `docs/dr-1-kubernetes-distribution.md` |
| Repo inside VM | `/opsflow` |

## Prerequisites (Windows host)

- VirtualBox and Vagrant installed; hardware virtualisation (VT-x/AMD-V) enabled in BIOS.
- If Hyper-V / WSL2 / "Virtual Machine Platform" is on, VirtualBox can be very slow or fail to start the VM. Report it in the team chat and use another teammate's laptop until fixed.
- About 10 GB free disk; at least 16 GB host RAM recommended (Handbook §1.8).

## Use

Run from PowerShell in this `dev-vm` folder:

```powershell
vagrant up                                   # create + provision
vagrant ssh -c "kubectl get nodes -o wide"   # node must be Ready
vagrant halt                                 # stop (keeps the VM)
vagrant destroy -f                           # delete
powershell -ExecutionPolicy Bypass -File .\rebuild-test.ps1   # timed destroy + up with evidence log
```

## Files

| File | Purpose |
|---|---|
| `Vagrantfile` | VM definition (box, size, network, synced folder, provisioner) |
| `scripts/provision-k3s.sh` | Installs K3s, waits for the node to be Ready, sets kubeconfig for the `vagrant` user. Re-runnable. |
| `rebuild-test.ps1` | Rebuild proof for Redmine: destroy → up (timed) → `kubectl get nodes` → host reachability; writes `rebuild-<time>.log` |

## Troubleshooting

| Symptom | Likely cause / fix |
|---|---|
| `VT-x is not available` / VM very slow | Hyper-V or WSL2 holds virtualisation — see Prerequisites |
| `/bin/bash^M: bad interpreter` | Script checked out with CRLF; repo `.gitattributes` forces LF for `*.sh` — re-clone or `git add --renormalize .` |
| Node never Ready | `vagrant ssh -c "sudo journalctl -u k3s --no-pager \| tail -50"` |
| Host cannot reach 192.168.56.10 | VirtualBox host-only adapter missing — VirtualBox → Network → Host-only Networks |
