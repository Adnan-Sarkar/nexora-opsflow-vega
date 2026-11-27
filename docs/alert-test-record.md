# Dashboard and availability alert test record

**Team:** Vega · **Date:** 27 Nov 2026 · **Owner:** Ramiza Rahman Parsha
**Redmine:** D5-01 (#658209) · D5-01.1 (#658210) · D5-01.2 (#658211)

**Result:** the dashboard compares DEV and PROD from real collected data, and the availability alert **fired 74 s
after OpsFlow went down and resolved 60 s after it recovered** (test PASS, 27 Nov 2026, 04:23–04:26 UTC).

## Dashboard (D5-01.1)

Grafana dashboard **Nexora OpsFlow — Team Vega** (`monitoring/dev/30-grafana.yaml`, provisioned from code), at
`http://192.168.56.10:30300` in the DEV VM. Every panel compares DEV and PROD through the `env` label, from metrics
the team Prometheus actually collected (DR-4).

| Panel | Shows | Query (shortened) |
|---|---|---|
| OpsFlow backend up (DEV / PROD) | Backend replicas answering scrapes | `sum(up{env=…,job="opsflow-backend"})` |
| PROD metrics path reachable | DEV-VM Prometheus can pull PROD (TLS + auth) | `sum(up{job="prod-federation"})` |
| Availability alerts firing | `OpsFlowDown` alerts currently firing | `count(ALERTS{alertname="OpsFlowDown",alertstate="firing"})` |
| Availability (DEV vs PROD) | Replicas up and available — the alert's signal; red band = alert firing | `up` + `kube_deployment_status_replicas_available` |
| API requests/s, error ratio, p95 latency, by route | User/API traffic only — `/health/*` probe calls excluded | `rate(opsflow_http_requests_total{route!~"/health.*"}[5m])` |
| Pod restarts, ready pods | Kubernetes workload health | kube-state-metrics |
| Backend memory and CPU per pod | Resource use against the 256 MiB limit | process metrics |

**Real data:** read-only API traffic through the frontend, as a user would call it (GET `/api/version`,
`/api/products`, `/api/orders`, `/api/dashboard`), with `monitoring/scripts/generate-traffic.sh` from the DEV VM:

| Run (local time, UTC+6) | DEV | PROD |
|---|---|---|
| 09:39–09:49 | — (script used the wrong DEV address; fixed: the DEV frontend Service is ClusterIP-only) | 656 requests, 0 failed |
| after the fix, 5 min | requests OK (dev request, route and latency lines on the dashboard; 0 % errors) | requests OK |

Observed on the dashboard during the window: API ≈ 1 req/s per environment, p95 latency ≈ 26 ms DEV / ≈ 10 ms PROD,
error ratio 0 % in both, PROD backend scaled 2 → 6 → 2 by a teammate's test (≈ 09:37–09:43) — visible live.

Two panel fixes found while checking the first screenshot (in this version): the federation box showed two values
(`up or vector(0)` → `sum(up) or vector(0)`), and the error ratio showed "No data" when there were no errors
(now `1 − non-5xx share`, i.e. 0 %).

Evidence on #658210: dashboard screenshots (top and bottom, Last 30 minutes).

## Availability alert (D5-01.2)

**Rule** `OpsFlowDown` (`monitoring/dev/23-prometheus-rules.yaml`), one per environment, evaluated every 30 s by the
team Prometheus outside PROD:

- fires when, for **1 minute**, no backend replica answers a scrape **or** Kubernetes reports **0 available**
  replicas (covers: pods gone or crashing, node or PROD unreachable, pods running but not ready — e.g. MySQL down);
- `or vector(0)` treats "no data at all" as down, so deleting every pod cannot hide an outage;
- resolves as soon as a replica is up and available again;
- `ProdMetricsPathDown` (warning) separates "PROD is down" from "we cannot see PROD".

Verified before deployment with `promtool test rules` (3 scenarios: DEV down and recovered, PROD unreachable,
pods running but not ready — all passed).

**Test** — `monitoring/scripts/alert-test.sh` on 27 Nov 2026 (DEV only; PROD not touched): the DEV backend was
scaled from 1 to 0 replicas, then restored.

| Step | UTC | Local (UTC+6) | From outage start |
|---|---|---|---|
| OpsFlow DEV taken down (backend 1 → 0) | 04:23:36 | 10:23:36 | 0 s |
| Alert **pending** (`activeAt` 04:23:48) | 04:23:52 | 10:23:52 | +16 s |
| Alert **firing** | 04:24:50 | 10:24:50 | +74 s |
| Restore started (backend 0 → 1) | 04:24:50 | 10:24:50 | — |
| Backend Ready again | 04:25:03 | 10:25:03 | +13 s after restore |
| Alert **resolved** | 04:25:50 | 10:25:50 | +60 s after restore |

**Result: PASS** — the alert fired and resolved.

Why these times: pending at the first rule evaluation after the scale-down (≤ 30 s); firing after the `for: 1m`
window; resolved after the next scrape (30 s) and the next evaluation (30 s) saw the backend again. Worst-case time
to fire is therefore about 1.5 minutes after an outage starts — acceptable for this engagement; a shorter `for` would
risk alerts on a single missed scrape.

Evidence on #658211:

1. `d5-01-alert-test-20261127-0423.log` (full run with timestamps)
2. Prometheus graph of `ALERTS{alertname="OpsFlowDown",env="dev"}`: *pending* 04:23:55–04:24:55, *firing*
   04:24:55–04:25:55 UTC, then nothing (resolved)
3. Grafana: DEV backend line down to 0 and the red `OpsFlowDown firing` band ≈ 10:24:30–10:25:50
4. Prometheus *Alerts* page after the test: all 3 rules inactive
