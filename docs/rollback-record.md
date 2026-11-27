# Release, scaling and rollback record (PROD)

**Team:** Vega · **Date:** 27 Nov 2026 · **Owner:** Ramiza Rahman Parsha
**Redmine:** D5-02 (#658212) · D5-02.1 (#658213) · D5-02.2 (#658214)

**Result:** after adding a `preStop` pause (found by this drill), a release, a scale-out and scale-in, and a
deliberately bad release with rollback all ran on PROD with **0 failed user requests out of 4,225**. The bad release
was **detected in 91 s** (it never received traffic) and **rolled back in under 1 s**.

All drills ran on PROD (`opsflow-prod`, node 3.19.44.99) with `scripts/aws/prod-drill.ps1` → `prod-release-drill.sh`,
while `scripts/aws/availability-probe.ps1` called OpsFlow through the real user path (Elastic IP → Traefik → frontend
nginx → backend, `GET /api/version`) every 250 ms and recorded every failed request. Times are UTC (local = UTC+6).

## Starting point

| Setting | Value | Effect |
|---|---|---|
| Replicas | 2 frontend, 2 backend | one pod can be replaced while the other serves |
| Rolling update | `maxSurge: 1`, `maxUnavailable: 0` (both deployments) | a new pod is added first; an old pod is removed only when the new one is Ready |
| Readiness probe | backend `/health/ready` (checks MySQL) | a pod gets traffic only when it can really serve |
| Image | `opsflow-vega-backend:b563b90` (v1.0.0), backend revision 4 | |

## D5-02.1 Release b563b90 → c768c96 — the drill found a gap

| Item | Value |
|---|---|
| Release | `opsflow-backend` `b563b90` → `c768c96` (latest pipeline image from `main`; backend code unchanged) |
| Started → complete | 05:10:55 → 05:11:08 — **13 s** (revision 5) |
| Probe #1 (05:06:26–05:14:10) | 1,695 requests, **2 failed**: 05:11:03.3 `ERR` (3 s timeout), 05:11:09.1 `502` |

**Cause:** when an old pod is stopped it gets `SIGTERM` and the backend closes at once, while Kubernetes still needs a
moment to remove it from the Service and Traefik. Requests routed to it in that moment fail. `maxUnavailable: 0` and
readiness protect new pods, not old pods while they shut down.

**Fix (05:21:29, 14 s):** a `preStop` pause — backend sleeps 10 s, frontend 5 s before `SIGTERM` (grace period 30 s),
so a stopping pod keeps serving until traffic has moved away. Applied with `prod-drill.ps1 -Action harden` and
committed in `k8s/prod/05-backend-deployment.yaml` and `07-frontend-deployment.yaml` so a rebuild keeps it.

## D5-02.1 Zero-downtime release and scaling (after the fix)

Probe #2, 05:22:37–05:33:17 (640 s): **2,349 requests, 0 failed (100 %)**.

| Step | Started (UTC) | Complete | Duration | Failed requests |
|---|---|---|---|---|
| Rolling release (re-deploy of `c768c96`, revision 6) | 05:23:19 | 05:23:32 | **13 s** | **0** |
| Scale out backend 2 → 4 | 05:24:54 | 05:25:01 | **7 s** to all Ready | **0** |
| Scale in backend 4 → 2 | 05:26:36 | 05:26:37 | **1 s** (pods then drain for 10 s) | **0** |

Resource use at 4 backend replicas (`kubectl top`, 05:25): new backend pods ≈ 25 MiB each (≈ 60m CPU while starting,
8m idle); node **328m CPU (16 %)**, **2,121 MiB (55 %)** of the t3a.medium — doubling the backend leaves ample headroom.
Back at 2 replicas, as declared in `k8s/prod/05-backend-deployment.yaml`.

## D5-02.2 Deliberately bad release and rollback

**The bad release:** `opsflow-backend` was given `DB_HOST=mysql-does-not-exist.invalid` — a configuration mistake that
passes a build but breaks the app. The new pod starts, `/health/ready` fails, so it never receives traffic, and the
rollout cannot continue (`maxUnavailable: 0` keeps both old pods serving).

Probe #3, 05:37:46–05:46:12 (506 s): **1,876 requests, 0 failed (100 %)**.

| Step | Time (UTC) | Duration |
|---|---|---|
| Bad release applied (revision 9) | 05:42:42 | — |
| **Detected**: rollout not complete, new pod `64478dbdc6-lbjl2` **0/1** (not ready), old pods `7dbbcc4b89-*` 1/1 | 05:44:13 | **91 s** |
| Rollback started (`kubectl rollout undo`) | 05:45:42 | — |
| **Rollback complete**, 2/2 Ready, bad pod terminating | 05:45:43 | **< 1 s** |
| `DB_HOST` override after rollback | empty — removed | |
| Image after rollback | `c768c96` (revision 10 = the template of revision 6) | |

Why the rollback is instant: the good ReplicaSet never scaled down — its two pods stayed Ready and in service the
whole time — so `rollout undo` only points the deployment back to it and removes the bad pod.

(An earlier run of the same drill at 05:31:09 behaved identically — detected after ~90 s, rolled back, 0 failed
requests in probe #2 — but its output was cut short by a PowerShell wrapper bug, fixed before the re-run above.)

## Evidence

Logs (attached to Redmine, not committed — `*.log`/CSV are local): `d5-02-status-*.log`, `d5-02-release-*.log`,
`d5-02-harden-*.log`, `d5-02-restart-*.log`, `d5-02-scale-*.log` (×2), `d5-02-bad-release-20261127-114232.log`,
`d5-02-rollback-20261127-114532.log`; probe summaries `d5-02-probe-before-fix-summary.log`, probe #2 and #3 summaries
and CSVs. Grafana screenshot of 05:05–05:50 UTC (11:05–11:50 local): backend replicas 2 → 4 → 2, error ratio 0 %,
`OpsFlowDown` did not fire.

## Lessons and follow-ups

- **Measure from the user's side.** The rollout itself reported success at 13 s; only the probe showed 2 failed
  requests. A preStop pause closed the gap — now committed in the PROD manifests.
- **Readiness probes stop bad configuration before users see it**: the broken pod never got traffic, and
  `maxUnavailable: 0` kept full capacity throughout.
- `kubectl rollout undo` warns that it does not update `last-applied-configuration`; the manifests in Git stay the
  source of truth (the next `kubectl apply` / pipeline release restores consistency).
- Hardening roadmap: let the pipeline roll back automatically when `rollout status` fails after a release, and set
  `progressDeadlineSeconds` (≈ 120 s) so a stuck rollout is reported as failed by Kubernetes itself.
