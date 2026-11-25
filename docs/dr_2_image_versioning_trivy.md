# DR-2: Image versioning and the Trivy severity gate

| Field      | Value         |
| ---------- | ------------- |
| **Team**   | Vega          |
| **Date**   | 25 Nov 2026   |
| **Status** | Final (Day 3) |

---

## Context

Our Jenkins pipeline builds container images for `opsflow-vega-backend` and `opsflow-vega-frontend` on every merge to `main`, deploys to DEV (K3s), and later promotes the exact same image to AWS ECR and PROD without rebuilding.

We need two clear rules:

1. An image tagging scheme so every running container in DEV and PROD traces back to an exact Git commit.
2. A Trivy vulnerability gate that blocks unsafe images before deployment.

---

## Part 1: Image Versioning

### Options Considered

| Option                            | Pros                                                                         | Cons                                                      | Decision   |
| --------------------------------- | ---------------------------------------------------------------------------- | --------------------------------------------------------- | ---------- |
| `latest` only                     | Simple to reference                                                          | Cannot trace which commit is running; unreliable rollback | Rejected   |
| Semantic version only (`1.0.0`)   | Clean release label                                                          | Multiple merges to `main` overwrite the same tag          | Rejected   |
| Short Git SHA + traceable version | Immutable per commit; links app version to commit; `v1.0.x` added on release | Slightly longer tag names                                 | **Chosen** |

### Decision

`scripts/build-images.sh` tags both images with two tags pointing to the same image digest:

| Tag Format                  | Example         | Purpose                                            |
| --------------------------- | --------------- | -------------------------------------------------- |
| `<short_sha>`               | `ce49aa7`       | Primary tag for DEV deploy and commit traceability |
| `<app_version>-<short_sha>` | `1.0.0-ce49aa7` | Links `backend/package.json` version to the commit |
| `v1.0.x`                    | `v1.0.0`        | Added on promotion to ECR and PROD (never rebuilt) |

Both images also record `APP_VERSION`, `GIT_SHA`, and `BUILD_DATE` in OCI image labels.

---

## Part 2: Trivy Severity Gate

### Options Considered

| Gate Policy                               | Behavior                                         | Risk / Trade-off                                                   | Decision   |
| ----------------------------------------- | ------------------------------------------------ | ------------------------------------------------------------------ | ---------- |
| Report only (`--exit-code 0`)             | Logs CVEs without failing                        | Vulnerable images still deploy to DEV and PROD                     | Rejected   |
| Fail on `CRITICAL` only                   | Stops critical bugs                              | Allows `HIGH` CVEs (e.g., `libexpat` DoS, `zlib` overflow) through | Rejected   |
| Fail on `HIGH,CRITICAL` (`--exit-code 1`) | Blocks both high and critical CVEs before deploy | Requires patching base images or triaging unfixed CVEs             | **Chosen** |

### Decision

Stage `4. Trivy Security Scan` in `Jenkinsfile` scans both `opsflow-vega-backend:<sha>` and `opsflow-vega-frontend:<sha>` using `aquasec/trivy:latest`:

| Setting          | Value                                                   | Reason                                                      |
| ---------------- | ------------------------------------------------------- | ----------------------------------------------------------- |
| Severity gate    | `--severity HIGH,CRITICAL --exit-code 1`                | Stops the pipeline if any `HIGH` or `CRITICAL` CVE is found |
| Report archiving | `archiveArtifacts 'reports/*.txt'` in `post { always }` | Keeps scan reports for both images even when the gate fails |
| Triage log       | `docs/trivy-triage.md`                                  | Tracks findings, fixes, and any future exceptions           |

---

## Consequences

- Base image updates are required whenever Trivy detects new `HIGH` or `CRITICAL` CVEs with available fixes.
- If a future CVE has no upstream fix yet, we document it in `docs/trivy-triage.md` with a justification and review date rather than weakening the gate.

---

## Evidence (Jenkins Runs)

| Build          | Commit             | Result                  | Findings & Action                                                                                                                                         |
| -------------- | ------------------ | ----------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Build `#7`** | `87c31cb`          | **FAILED** (Stage 4)    | Caught **20 CVEs** (`5 CRITICAL`, `15 HIGH`) in `opsflow-vega-frontend` (`nginxinc/nginx-unprivileged:stable-alpine`); reports archived.                  |
| **Build `#8`** | `ce49aa7` (step 1) | **FAILED** (Stage 4)    | Added `apk update && apk upgrade --no-cache` in `frontend/Dockerfile` (fixed 14 CVEs); gate caught remaining **6 `nginx` CVEs** (`4 CRITICAL`, `2 HIGH`). |
| **Build `#9`** | `ce49aa7`          | **PASSED** (All stages) | Switched frontend base to `nginxinc/nginx-unprivileged:alpine`; both images passed with **0 `HIGH` / `CRITICAL` CVEs** and **0 secrets**.                 |
