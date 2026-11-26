# Team monitoring platform — Team Vega (D4-04)

Prometheus + Grafana + kube-state-metrics, **deployed as code outside PROD** in the DEV VM
(Handbook 3.5, DR-4: `docs/dr-4-monitoring-connectivity.md`).

```
 Laptop browser ──host-only 192.168.56.10──►  DEV VM (K3s, namespace monitoring)
                                              ├─ Grafana      :30300  (admin + password)
                                              ├─ Prometheus   :30090  ─┬─► opsflow-dev backend pods /metrics (in-cluster)
                                              │                        ├─► kube-state-metrics (DEV)
                                              │                        └─► HTTPS + basic auth, pinned cert
                                              │                             office NAT 119.148.18.62
                                              ▼                                  │  SG: tcp 30909 from /32 only
                                       PROD EC2 3.19.44.99 (K3s, namespace monitoring)
                                              └─ prometheus-collector :30909 /federate (6 h retention)
                                                   ├─► opsflow-prod backend pods /metrics
                                                   └─► kube-state-metrics (PROD)
```

| Path | Contents |
|---|---|
| `dev/` | namespace, kube-state-metrics, Prometheus (RBAC, config, deployment), Grafana (+ provisioned data source and starter dashboard "Nexora OpsFlow — Team Vega") |
| `prod/` | namespace, kube-state-metrics, prometheus-collector (TLS + basic auth, NodePort 30909) |
| `scripts/make-secrets.sh` | DEV VM: creates `monitoring/.secrets/` once (TLS cert/key, scrape password + bcrypt hash, Grafana password) |
| `scripts/deploy-dev.sh` | DEV VM: deploys/updates the platform |
| `scripts/deploy-prod.ps1` + `apply-prod.sh` | laptop → PROD over SSH: deploys/updates the collector |
| `scripts/check-targets.sh` | DEV VM: evidence — every target up, every series labelled `team` + `env` |

**Labels:** every series carries `team="vega"` and `env="dev"` or `env="prod"` (set by Prometheus relabelling, kept through federation with `honor_labels`).

**Secrets:** `monitoring/.secrets/` is ignored by Git. Never commit it or paste its contents into Redmine or Teams.
The PROD copy lives only in the Kubernetes Secret `monitoring/prometheus-collector-web`; the upload folder on the node is deleted after applying.

## Operate

```bash
# DEV VM (vagrant ssh)
bash /opsflow/monitoring/scripts/make-secrets.sh      # once (or --rotate, then redeploy both sides)
bash /opsflow/monitoring/scripts/deploy-dev.sh
bash /opsflow/monitoring/scripts/check-targets.sh
```
```powershell
# Laptop, repo root, office network
.\monitoring\scripts\deploy-prod.ps1
```

| Symptom | Check |
|---|---|
| `prod-federation` down, *context deadline exceeded* | Office IP changed? `curl -s https://checkip.amazonaws.com` vs `monitoring_source_cidrs`; instance running? |
| `prod-federation` down, *401* | Password mismatch → `make-secrets.sh --rotate`, `deploy-dev.sh`, `deploy-prod.ps1` |
| `prod-federation` down, *x509* | Certificate expired (60 days) or Elastic IP changed → `make-secrets.sh --rotate` (with `PROD_IP=<new ip>`), redeploy both |
| PROD `opsflow-backend` missing | OpsFlow not deployed in `opsflow-prod` yet, or a NetworkPolicy blocks namespace `monitoring` → allow it on port 8080 |
