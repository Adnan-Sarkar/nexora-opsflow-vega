# Container images — Nexora OpsFlow (Team T06 Vega)

Redmine D2-01 · Handbook §3.1, §5.1, Appendix A

| | Backend | Frontend |
|---|---|---|
| Image name | `opsflow-vega-backend` | `opsflow-vega-frontend` |
| Dockerfile | `backend/Dockerfile` | `frontend/Dockerfile` (+ `frontend/nginx/default.conf.template`) |
| Base image | `node:24-alpine` (runtime: npm/npx/corepack/yarn removed) | build: `node:24-alpine` → runtime: `nginxinc/nginx-unprivileged:stable-alpine` |
| Build style | multi-stage: `deps` (prod deps via `npm ci --omit=dev`) → `runtime`; optional `test` target | multi-stage: `build` (Vite) → `runtime` (static files only) |
| Runs as | UID/GID `1000:1000` (`node`) — non-root | UID `101` (`nginx`) — non-root |
| Port | 8080 | 8080 (unprivileged, no root needed) |
| Probes | `/health/live`, `/health/ready` | `/healthz` (frontend-only), proxied `/health/*` |
| Config | env: `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD` (Secret), `DB_NAME`, `CORS_ORIGINS`, `APP_ENV`, `APP_VERSION` | env: `BACKEND_HOST` (default `opsflow-backend`), `BACKEND_PORT` (default `8080`) |
| Size (measured, tag `3a0bd1e`) | 261.7 MB uncompressed · 62.5 MiB compressed | 90.4 MB uncompressed · 24.5 MiB compressed |

## Tagging (D2-01.3; formalised in DR-2 on Day 3)

- Tag = **short Git commit SHA** (7 chars), e.g. `opsflow-vega-backend:3f9c2ab` (Handbook Appendix A). A build from uncommitted changes is tagged `<sha>-dirty` and is never deployed.
- No `latest` tag. Release tags (`v1.0.0`) are added to the *same* image on promotion (build once, promote everywhere).
- OCI labels record `revision` (commit), `version` (app version) and `created` (build time) — `docker image inspect` traces any running image to its commit.

## Routing (frontend nginx)

| Path | Goes to |
|---|---|
| `/`, `/orders`, … | `index.html` (single-page app), `Cache-Control: no-cache` |
| `/assets/*` | static hashed files, cached 1 year |
| `/api/*`, `/health/*` | backend `http://${BACKEND_HOST}:${BACKEND_PORT}` |
| `/metrics` | **404** — metrics are scraped from the backend Service only (ASM-08) |
| `/healthz` | `200 ok` — frontend liveness/readiness probe |

Notes for Kubernetes (D2-02):
- nginx resolves `BACKEND_HOST` at start-up: create the backend **Service** before (or with) the frontend Deployment.
- The browser calls `/api` on the frontend's own origin and sends an `Origin` header on POST/PATCH. The backend
  rejects unknown origins with 403, so **`CORS_ORIGINS` must contain the frontend URL** (e.g. `http://192.168.56.10:<nodePort>`).
- nginx writes its rendered config to `/etc/nginx/conf.d` at start-up — do not set `readOnlyRootFilesystem` on the frontend without an `emptyDir` there.

## Build and import into K3s (DEV VM)

```bash
vagrant ssh
bash /opsflow/scripts/build-images.sh      # build both, tag with commit SHA, import into K3s containerd
bash /opsflow/scripts/verify-images.sh     # sizes, users, labels, no secrets, smoke test, K3s image list
```
Manifests use `image: opsflow-vega-<component>:<sha>` with `imagePullPolicy: IfNotPresent`.
