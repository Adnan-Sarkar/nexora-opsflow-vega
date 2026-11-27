# DR-1: Kubernetes distribution for DEV and PROD

**Team:** Vega · **Date:** 24 Nov 2026 (draft) · 25 Nov 2026 (final) · **Status:** Final

**Redmine:** #656717 (DEV measurements) · #657260 D3-04.3 (PROD measurements, final)

## Context

OpsFlow (frontend, backend, MySQL) must run on a single-node Kubernetes cluster in two places:

- **DEV:** one Ubuntu VM on our workstation (Vagrant), together with Jenkins.
- **PROD:** one EC2 instance on AWS, created with Terraform.

The handbook allows K3s, Kind or Minikube. Amazon EKS is not allowed. The PROD cluster must start again by itself
after a reboot.

## Options

| | K3s | Kind | Minikube |
|---|---|---|---|
| Lightweight | Yes | Medium | No |
| Needs Docker | No | Yes | Yes |
| Starts after reboot | Yes (systemd service) | No | Needs extra setup |
| Easy to install | One command | Several steps | Several steps |
| Good for PROD on EC2 | Yes | No | No |

## Decision

We use **K3s in both DEV and PROD**, the same release in both: **v1.37.2+k3s1**.

## Why

1. It restarts by itself after a reboot, which PROD requires.
2. It is light, so it fits a small EC2 instance and the DEV VM.
3. DEV and PROD use the same setup.
4. It installs with one command, so it is easy to automate with Vagrant and Terraform.

## Why not the others

- **Kind:** made for testing. It runs inside Docker and does not restart by itself after a reboot.
- **Minikube:** made for local development. It is heavier and harder to run on EC2.

## Consequences

- The Kubernetes API is never public (see DR-3).
- Images must be linux/amd64 for the EC2 instance.

## Evidence (Day 2 and Day 3)

**DEV:** measured live on `nexora-vega-dev` (4 vCPU, 8 GiB RAM, K3s v1.37.2+k3s1) on 24 Nov 2026 using
`kubectl top nodes`, `kubectl top pods -n kube-system`, `kubectl top pods -n opsflow-dev`, `free -h`,
and a timed `vagrant reload`.

**PROD:** measured live on `nexora-vega-prod-node` (EC2 t3a.medium in us-east-2a: 2 vCPU, 4 GiB RAM, 30 GiB gp3,
Ubuntu 24.04, K3s v1.37.2+k3s1, built by Terraform) on 25 Nov 2026 at 06:41 UTC using `kubectl top nodes`,
`kubectl top pods -n kube-system`, `free -h`, `df -h /`, and the scripted reboot test
(`scripts/aws/prod-reboot-test.ps1`).

| Item | DEV VM | PROD EC2 |
|---|---|---|
| **CPU and RAM used by K3s** | Total (kube-system): 88m CPU, 335Mi RAM<br>coredns: 22m CPU, 73Mi RAM<br>metrics-server: 62m CPU, 79Mi RAM<br>traefik: 3m CPU, 132Mi RAM<br>local-path-provisioner: 1m CPU, 49Mi RAM<br>svclb-traefik: 0m CPU, 2Mi RAM | Total (kube-system): 10m CPU, 303Mi RAM<br>coredns: 2m CPU, 67Mi RAM<br>metrics-server: 6m CPU, 73Mi RAM<br>traefik: 1m CPU, 118Mi RAM<br>local-path-provisioner: 1m CPU, 43Mi RAM<br>svclb-traefik: 0m CPU, 2Mi RAM<br>Node total (idle, kubectl top nodes): 80m CPU (4% of 2 vCPU), 1362Mi RAM (35%)<br>OS memory (free -h): 1.1Gi used / 3.8Gi total (2.7Gi available)<br>Disk: 3.4 GB used of 29 GB (13%) |
| **CPU and RAM with OpsFlow running** | Node total (kubectl top nodes): 700m CPU (17% of 4 vCPU), 2788Mi RAM (35% of 8 GiB)<br>OS memory (free -h): 2.2Gi used / 7.8Gi total (5.5Gi available)<br>OpsFlow pods total: 163m CPU, 451Mi RAM<br>mysql-0: 130m CPU, 423Mi RAM<br>opsflow-backend: 32m CPU, 24Mi RAM<br>opsflow-frontend: 1m CPU, 4Mi RAM | Not deployed on PROD until Day 4 (D4-01) — **to be confirmed then**.<br>Estimate from the DEV pod figures with 2 replicas of frontend and backend: ≈ 165m CPU, ≈ 480Mi RAM for OpsFlow, so the node at ≈ 1.85Gi of 3.8Gi (≈ 48%), leaving ≈ 2Gi for the monitoring and CloudWatch agents |
| **Time to be Ready after reboot** | 141.9 s (~2m 22s) measured via `vagrant reload` until `kubectl get nodes` reported Ready | **105 s** from the reboot request until the node was Ready with K3s active over SSH (EC2 status checks OK after 62 s); no manual step. First boot: K3s Ready about 36 s after the instance started (user data) |

## Confirmation of the decision (final)

- **Same distribution and version in both environments:** K3s v1.37.2+k3s1 in DEV and PROD, so DEV is a faithful
  rehearsal of PROD.
- **Reboot requirement met:** K3s runs as an enabled systemd service; the PROD reboot test brought the node back to
  Ready in 105 s with no manual step.
- **Instance size justified by measurement:** idle K3s uses 303Mi RAM and about 10m CPU on PROD; with OpsFlow
  (estimated ≈ 480Mi) the 4 GiB t3a.medium stays around half used — the smallest instance the measurements support
  (AWS Usage Guidelines 4.3, 7.5). DEV needs more memory because it also runs Jenkins.
- **Storage:** K3s's built-in local-path provisioner gives MySQL its persistent volume on the encrypted gp3 root volume.
- **Automation:** DEV is provisioned by Vagrant; PROD by Terraform user data — both rebuild with no manual steps.

## Risks observed

- **DEV VM CPU stalls on one Windows host** (kernel RCU-stall warnings): MySQL's first start once took about 18 minutes.
  The MySQL startupProbe allowance was raised to cover it (D2-02.2 / D2-03). PROD on EC2 did not show this.
- **Single node = single point of failure** in both environments, by design for this engagement. The HA design and its
  cost go into the Production Hardening Roadmap (Day 5).
- **Memory headroom on PROD:** to be re-checked on Day 4 with OpsFlow, MySQL and the monitoring agents running; if
  available memory falls below about 500Mi, the decision is revisited (t3a.large) and recorded here.
