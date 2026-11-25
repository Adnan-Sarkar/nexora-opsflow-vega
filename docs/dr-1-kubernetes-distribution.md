# DR-1 — Kubernetes distribution for DEV and PROD

| Field | Value |
|---|---|
| Status | **Draft** (Mon 23 Nov 2026). Updated with measured resource use Tue 24 Nov; **final** Wed 25 Nov (Handbook §3.7) |
| Owner | Adnan Sarkar (Redmine D1-04.3) |
| Reviewers | Ramiza Rahman Parsha, Tanvir Hasanat |
| Related | Architecture diagram v1 (`docs/architecture-v1.png`), assumptions log A-02 |

## 1. Context

- OpsFlow needs a **single-node Kubernetes cluster in two places**: the DEV VM (Vagrant, Ubuntu, on our Windows laptops) and one EC2 instance in PROD (Handbook §3.2, §3.3).
- Allowed distributions are **K3s, Kind or Minikube**. Amazon EKS and any managed Kubernetes are not permitted (§3.2, §3.3, §3.8). Helm, Argo CD and service meshes are excluded (§3.8).
- The PROD cluster and its workloads must **come back after an instance reboot with no manual steps** (§3.6, §8.4).
- MySQL needs **persistent storage** in both environments: a persistent volume in DEV and EBS-backed storage in PROD (§3.2, §3.3).
- The **AWS budget is $10** for the whole engagement (§1.8, §5.5), so the PROD instance must be small and the distribution light.
- The DEV VM also hosts Jenkins and probably the monitoring platform (§3.2, §3.4, §3.5), so the cluster's own overhead matters.

## 2. Options considered

The team first proposed **MicroK8s**. It was **rejected** because it is not on the allowed list in §3.2 and §3.3.

> Before merging, check every row below against the official docs (k3s.io / docs.k3s.io, kind.sigs.k8s.io, minikube.sigs.k8s.io). Each of us must be able to defend it at review (Handbook §4.7, §12.5).

| Criterion (why it matters) | K3s | Kind | Minikube |
|---|---|---|---|
| How it runs | Single binary, installed as a **systemd service** by the official install script | Kubernetes **nodes run as Docker containers** | Local cluster created through a **driver** (e.g. docker, VM drivers, or `none`) |
| Main purpose (per its docs) | Lightweight, production-capable Kubernetes for edge / small servers | Testing Kubernetes and CI | Local learning and development |
| Starts by itself after reboot (§3.6) | Yes: systemd service enabled at install | Depends on the Docker containers restarting; extra care needed | Needs `minikube start` again (user-level tool), unless we add our own service |
| Needs Docker inside the VM / instance | No: bundles its own container runtime (containerd) | Yes | Usually (docker driver); nested inside our VM |
| Storage for MySQL PV | Built-in local-path provisioner (default StorageClass) | Built-in default StorageClass | Default storage-provisioner add-on |
| Ingress / exposing the app | Traefik ingress and a built-in service load balancer included (can be disabled) | Needs extra port-mapping config to reach the host | Add-ons or `minikube service` / tunnel |
| Same tool in DEV and PROD | Yes: same install script on Vagrant VM and EC2 | Possible, but unusual for a server | Possible, but unusual for a server |
| Fits the $10 budget (small instance) | Designed for low resource use | Extra Docker layer | Extra driver layer |
| Measured idle footprint in our DEV VM | `<fill from Evidence §5>` | `<only if we test it>` | `<only if we test it>` |

## 3. Decision

We use **K3s, single node, in both DEV and PROD**. The version is pinned in `dev-vm/scripts/provision-k3s.sh` (`INSTALL_K3S_VERSION=<pinned version>`), and the same version is used on EC2 on Day 3.

Reasons:

1. It starts automatically after a reboot as a systemd service, which directly supports the §3.6 instance-resilience test.
2. There is no Docker or extra driver layer, so the overhead is lowest, which matters for the $10 budget and the shared DEV VM.
3. Storage (local-path) and ingress are built in, and no excluded tool (Helm, Argo CD) is needed.
4. One install method for both environments means one runbook and less to learn.

## 4. Consequences

**Positive**

- One cluster technology across DEV and PROD.
- Fast rebuild: `vagrant destroy` + `vagrant up` gives a Ready node with no manual steps (D1-05).
- Small instance size possible on AWS (decided on Day 3, within the AWS Usage Guidelines).

**Negative / follow-ups**

- **Images:** K3s uses containerd, not Docker. On Day 2, images built in the VM must be imported into K3s or pulled from a registry. This design is decided in D2-01/D2-02.
- **ECR pulls in PROD:** K3s must authenticate to ECR using the instance IAM role, with no long-lived keys on the server (§5.2). Designed in D3-05.
- **Bundled Traefik / ServiceLB:** we decide on Day 2 whether to keep them or disable them for our chosen entry point.
- **Single node = single point of failure.** This is accepted by the brief (HA is designed and costed only, §1.6) and goes into the Production Hardening Roadmap on Day 5.

## 5. Evidence (own measurements — fill in, never copy)

DEV VM size used: **4 vCPU / 8 GB RAM** (Handbook §3.2 recommendation). Reason: K3s + OpsFlow + Jenkins, with the monitoring platform possibly added later. To be re-checked on Day 4.

Commands, run on the DEV VM after a clean `vagrant up` (paste the real output with date and time):

```text
$ date
<paste>
$ k3s --version
<paste>
$ kubectl get nodes -o wide
<paste>
$ free -m
<paste>
$ kubectl top node
<paste>
$ systemctl is-enabled k3s && systemctl is-active k3s
<paste>
```

Day 2 update: add `kubectl top pods -A` with OpsFlow and Jenkins running, then compare against the VM size.

## 6. Change log

| Date | Change | By |
|---|---|---|
| 2026-11-23 | Draft: options compared, K3s chosen, MicroK8s rejected (not allowed) | Adnan |
