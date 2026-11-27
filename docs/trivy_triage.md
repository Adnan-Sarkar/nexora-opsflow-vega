# Trivy Triage Table (v1) — Team Vega

**Last updated:** 27 Nov 2026 (Day 5 release freeze)
**Pipeline gate:** `--severity HIGH,CRITICAL --exit-code 1`
**Current status:** **0 `HIGH` / `CRITICAL` vulnerabilities** in both images as of Jenkins Build `#9` (`ce49aa7`).

---

## 1. Current Scan Summary (Build `#9` — `ce49aa7`)

| Image                           | Base Image                                           | HIGH | CRITICAL | Secrets | Gate Result |
| ------------------------------- | ---------------------------------------------------- | ---- | -------- | ------- | ----------- |
| `opsflow-vega-backend:ce49aa7`  | `node:24-alpine` (Alpine 3.24.4)                     | 0    | 0        | 0       | **PASS**    |
| `opsflow-vega-frontend:ce49aa7` | `nginxinc/nginx-unprivileged:alpine` + `apk upgrade` | 0    | 0        | 0       | **PASS**    |

---

## 2. Remediated Findings Log (Builds `#7` → `#9`)

All 20 `HIGH`/`CRITICAL` CVEs caught on Build `#7` (`87c31cb`) were fixed in `frontend/Dockerfile` without modifying any OpsFlow application code:

| Image                   | Library              | CVE(s)                                                                     | Severity | Installed → Fixed              | Action Taken                                                                                           | Status                 |
| ----------------------- | -------------------- | -------------------------------------------------------------------------- | -------- | ------------------------------ | ------------------------------------------------------------------------------------------------------ | ---------------------- |
| `opsflow-vega-frontend` | `brotli-libs`        | `CVE-2026-111497`                                                          | CRITICAL | `1.2.0-r1` → `1.2.1-r0`        | Added `apk update && apk upgrade --no-cache` in `frontend/Dockerfile`                                  | **Fixed** (Build `#8`) |
| `opsflow-vega-frontend` | `curl`, `libcurl`    | `CVE-2026-92392`                                                           | HIGH     | `8.22.0-r0` → `8.23.0-r0`      | Fixed via `apk upgrade --no-cache`                                                                     | **Fixed** (Build `#8`) |
| `opsflow-vega-frontend` | `libexpat`           | `CVE-2026-113351`, `CVE-2026-115506`, `CVE-2026-117610`, `CVE-2026-118370` | HIGH     | `2.9.0-r0` → `2.10.0-r0`       | Fixed via `apk upgrade --no-cache`                                                                     | **Fixed** (Build `#8`) |
| `opsflow-vega-frontend` | `libxml2`            | `CVE-2026-86144`                                                           | HIGH     | `2.13.9-r2` → `2.13.9-r3`      | Fixed via `apk upgrade --no-cache`                                                                     | **Fixed** (Build `#8`) |
| `opsflow-vega-frontend` | `libxslt`            | `CVE-2026-125350`, `CVE-2026-87636`, `CVE-2026-9947`                       | HIGH     | `1.1.43-r3` → `1.1.43-r4`      | Fixed via `apk upgrade --no-cache`                                                                     | **Fixed** (Build `#8`) |
| `opsflow-vega-frontend` | `musl`, `musl-utils` | `CVE-2026-107891`                                                          | HIGH     | `1.2.6-r2` → `1.2.6-r3`        | Fixed via `apk upgrade --no-cache`                                                                     | **Fixed** (Build `#8`) |
| `opsflow-vega-frontend` | `zlib`               | `CVE-2026-85091`                                                           | HIGH     | `1.3.2-r0` → `1.4-r0`          | Fixed via `apk upgrade --no-cache`                                                                     | **Fixed** (Build `#8`) |
| `opsflow-vega-frontend` | `nginx`              | `CVE-2026-113425`, `CVE-2026-121810`, `CVE-2026-123007`, `CVE-2026-123633` | CRITICAL | `1.30.6-r1` → patched mainline | Switched base from `nginxinc/nginx-unprivileged:stable-alpine` to `nginxinc/nginx-unprivileged:alpine` | **Fixed** (Build `#9`) |
| `opsflow-vega-frontend` | `nginx`              | `CVE-2026-118899`, `CVE-2026-123634`                                       | HIGH     | `1.30.6-r1` → patched mainline | Switched base from `nginxinc/nginx-unprivileged:stable-alpine` to `nginxinc/nginx-unprivileged:alpine` | **Fixed** (Build `#9`) |

---

## 3. Release Freeze Verification (Fri 27 Nov 2026 — `5c1fa3b`)

- **Verified Date:** 27 Nov 2026 (Day 5 Release Freeze)
- **Active PROD Release Tag:** `5c1fa3b` (rebuilt EC2 node `i-0884607df9861ef37`, `http://3.19.44.99`)
- **Gate Compliance:** Both `opsflow-vega-backend:5c1fa3b` and `opsflow-vega-frontend:5c1fa3b` passed the Trivy gate (`--severity HIGH,CRITICAL --exit-code 1`) with **0 `HIGH` / `CRITICAL` vulnerabilities** and **0 exposed secrets** prior to ECR push and PROD promotion.
