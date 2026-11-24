# DEV Kubernetes workloads — Nexora OpsFlow (Team T06 Vega)

Namespace `opsflow-dev` on the single-node K3s cluster in the DEV VM. Redmine D2-02 / D2-03.

| File | Object | Owner ticket |
|---|---|---|
| `k8s/dev/00-namespace.yaml` | Namespace `opsflow-dev` | D2-02.1 |
| `k8s/dev/01-mysql-secret.example.yaml` | Secret template `mysql-credentials` (live Secret created by `deploy-mysql.sh`, never committed) | D2-02.1 |
| `k8s/dev/02-backend-configmap.yaml` | ConfigMap `opsflow-backend-config` | D2-02.1 |
| `k8s/dev/03-mysql-service.yaml`, `04-mysql-statefulset.yaml` | MySQL 8.4 headless Service + StatefulSet with PVC | D2-03 |
| `k8s/dev/05-backend-deployment.yaml` | Deployment `opsflow-backend` | D2-02.2 |
| `k8s/dev/06-backend-service.yaml` | Service `opsflow-backend` (ClusterIP :8080) | D2-02.2 |
| `k8s/dev/07-frontend-deployment.yaml` | Deployment `opsflow-frontend` | D2-02.2 |
| `k8s/dev/08-frontend-service.yaml` | Service `opsflow-frontend` (ClusterIP :80) | D2-02.2 |

## Workload settings (D2-02.2)

| | Backend | Frontend |
|---|---|---|
| Image | `opsflow-vega-backend:<sha>` | `opsflow-vega-frontend:<sha>` |
| Pull policy | `IfNotPresent` (images imported into K3s, no registry) | same |
| Config | ConfigMap `opsflow-backend-config` + `DB_USER`/`DB_PASSWORD` from Secret `mysql-credentials` | `BACKEND_HOST=opsflow-backend`, `BACKEND_PORT=8080` |
| Startup probe | `GET /health/live` (up to 60 s) | — |
| Liveness probe | `GET /health/live` — restart only if Node stops answering | `GET /healthz` |
| Readiness probe | `GET /health/ready` — no traffic while MySQL is unreachable | `GET /healthz` |
| Requests / limits | 100m / 128Mi → 500m / 256Mi | 50m / 32Mi → 250m / 128Mi |
| Security | uid 1000, non-root, read-only root FS (`/tmp` emptyDir), no privilege escalation, all capabilities dropped, RuntimeDefault seccomp, no service-account token | uid 101, same; writable emptyDirs only for `/etc/nginx/conf.d` and `/tmp` |
| Labels | `app`, `team=vega`, `env=dev`, `app.kubernetes.io/*` (Handbook Appendix A) | same |
| Updates | RollingUpdate, `maxUnavailable: 0`, `maxSurge: 1` | same |

Why readiness ≠ liveness on the backend: if MySQL is down the API should stop receiving traffic
(readiness fails) but must **not** be restarted in a loop (liveness only checks the process).

## Deploy / verify (inside the DEV VM)

```bash
bash /opsflow/scripts/build-images.sh                 # build + import images (tag = commit SHA)
bash /opsflow/dev-vm/scripts/deploy-mysql.sh          # namespace, ConfigMap, Secret, MySQL (once)
bash /opsflow/dev-vm/scripts/deploy-app.sh <sha>      # backend + frontend
bash /opsflow/scripts/verify-dev-k8s.sh               # evidence log
```

Browser access from the host (NodePort 30080, matching `CORS_ORIGINS`) is D2-02.3.
