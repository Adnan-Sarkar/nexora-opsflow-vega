# PROD Release Downtime Measurement — Team T06 Vega

- **Date:** 27 November 2026
- **Redmine Task:** `#658453`
- **Pipeline Run:** Jenkins `opsflow-vega-ci` Build `#54` (`RELEASE_TAG=v1.0.0`, Stage 9 `25s`, Stage 10 `8s`)
- **Target Endpoint:** `[http://3.19.44.99/api/products?limit=2](http://3.19.44.99/api/products?limit=2)` (Traefik → Frontend Nginx → Backend API → MySQL)

## Measurement Method

A continuous `curl` loop (0.5 s interval, 2 s timeout) ran against live PROD throughout Jenkins Stages 8–10 (`Approve PROD Release` → `Promote to PROD` → `Verify PROD & Compare Digests`).

## Result

| Metric                        | Measured Value                |
| ----------------------------- | ----------------------------- |
| **Total Requests Sent**       | **328**                       |
| **HTTP `200 OK` Responses**   | **328**                       |
| **Failed Requests**           | **0**                         |
| **Measured Release Downtime** | **0 seconds (zero-downtime)** |

## Conclusion

With `maxUnavailable: 0`, readiness probes, and graceful `preStop` handling across 2× `opsflow-frontend` and 2× `opsflow-backend` replicas, Jenkins rolling promotion to PROD completed with **zero dropped requests and zero user-facing downtime**.
