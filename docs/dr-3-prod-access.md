# DR-3: Secure Jenkins Access to PROD

- **Date:** 2026-11-26
- **Owner:** Adnan Sarkar (`D4-02.2`, Redmine `#657631`)
- **Team:** T06 Vega (`nexora-opsflow-vega`)
- **Status:** Accepted

## Context

Jenkins runs inside the local DEV VM (`nexora-vega-dev`, `192.168.56.10`) behind NAT on the office network (`119.148.18.62/32`). The PROD K3s cluster runs on AWS EC2 (`nexora-vega-prod-node`, Elastic IP `3.19.44.99`). To promote release `v1.0.x` images from Jenkins to PROD without exposing the Kubernetes API to the public internet or granting cluster-admin credentials to the CI runner, we need a reproducible, least-privilege access path.

## Decision

1. **Network Access (Firewall):** Restrict TCP port `6443` (Kubernetes API) in `terraform/prod/vega.auto.tfvars` (`kube_api_source_cidrs = ["119.148.18.62/32"]`) so only the approved office `/32` IP can reach the PROD K3s API (`0.0.0.0/0` is never allowed). K3s already signs its API server TLS certificate with `--tls-san 3.19.44.99`.
2. **Authentication & RBAC (Least Privilege):** Instead of storing the full admin `/etc/rancher/k3s/k3s.yaml` in Jenkins, define a dedicated `jenkins-deployer` `ServiceAccount`, `Role`, and `RoleBinding` in `k8s/prod/10-jenkins-deployer-rbac.yaml` scoped **strictly** to the `opsflow-prod` namespace.
   - Allowed: `get/list/watch/create/update/patch` on `deployments`, `replicasets`, `services`, `configmaps`, `ingresses`, and `get/list/watch` on `pods`, `pods/log`, `events`.
   - Denied: No `Secret` access (`mysql-credentials` cannot be read by Jenkins), no `StatefulSet` (`mysql`) modification, and no access outside `opsflow-prod`.
3. **Credential Storage:** Store the generated scoped `kubeconfig` in the **Jenkins Credential Store** as a Secret file (`k3s-prod-kubeconfig`). It is never committed to Git, baked into container images, or printed in console logs.

## Alternatives Considered

- **SSH Tunnel (port 22) with full `k3s.yaml`:** Keeps port `6443` closed on the security group, but requires managing an SSH private key inside Jenkins and typically uses `k3s.yaml` cluster-admin privileges unless paired with RBAC. Restricted `6443` (`/32` CIDR) + scoped `ServiceAccount` is simpler, cleaner to audit, and directly supported by `terraform/prod/security.tf`.
