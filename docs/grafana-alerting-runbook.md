# Grafana Alerting & Email Notification Runbook

**Team:** Vega · **Date:** 27 Nov 2026 · **Owner:** Tanvir Hasanat
**Redmine:** D5-01 (#658209) · D5-01.4 (#658456)

## 1. Overview

This runbook documents the setup and verification of the Grafana-managed alerting and Gmail SMTP notification pipeline on the `dev-vm` K3s environment (`192.168.56.10:30300`), covering 8 rules across `opsflow-availability.yml` (3 rules) and `opsflow-extended-alerts.yml` (5 rules).

## 2. Configure Gmail SMTP via Kubernetes Secret

1. Create `grafana-smtp-secret` in the `monitoring` namespace using a Gmail App Password:

       kubectl -n monitoring create secret generic grafana-smtp-secret \
         --from-literal=GF_SMTP_ENABLED="true" \
         --from-literal=GF_SMTP_HOST="smtp.gmail.com:587" \
         --from-literal=GF_SMTP_USER="<YOUR_GMAIL_ADDRESS>" \
         --from-literal=GF_SMTP_PASSWORD="<YOUR_16_CHAR_APP_PASSWORD>" \
         --from-literal=GF_SMTP_FROM_ADDRESS="<YOUR_GMAIL_ADDRESS>" \
         --from-literal=GF_SMTP_FROM_NAME="Nexora OpsFlow Grafana" \
         --from-literal=GF_SMTP_SKIP_VERIFY="false" \
         --dry-run=client -o yaml | kubectl apply -f -

2. Attach the secret to `deployment/grafana` and wait for rollout:

       kubectl -n monitoring set env deployment/grafana --from=secret/grafana-smtp-secret && \
       kubectl -n monitoring rollout status deployment/grafana

## 3. Configure Contact Point & Default Notification Policy

1. Open `[http://192.168.56.10:30300](http://192.168.56.10:30300)` and navigate to **Alerting -> Contact points -> + Add contact point**.
2. Set **Name** to `Team Vega Email`, **Integration** to `Email`, add team recipient addresses, verify with **Test -> Send test notification**, and click **Save contact point**.
3. Open **Alerting -> Notification policies**, edit **Default policy**, select `Team Vega Email` as the default contact point, and click **Update default policy**.

## 4. Import Availability & Extended Alert Rules

1. **Availability rules (`opsflow-availability.yml`):** Under **Alerting -> Alert rules -> Data source - managed**, import `/etc/prometheus/rules/opsflow-availability.yml` into folder `Team Vega/opsflow-availability.yml` (`OpsFlowDown` for DEV/PROD and `ProdMetricsPathDown`).
2. **Extended performance & stability rules (`monitoring/alerts/opsflow-extended-alerts.yml`):** Import via **Alerting -> Alert rules -> Import alert rules** (Prometheus-compatible YAML) using data source `Prometheus (Team Vega)` into folder `Team Vega/opsflow-extended-alerts.yml`:
   - `OpsFlowHighErrorRate` (`opsflow_http_requests_total` 5xx ratio > `0.05` for `2m`)
   - `OpsFlowHighLatencyP95` (`opsflow_http_request_duration_seconds_bucket` p95 > `0.5s` for `2m`)
   - `OpsFlowPodCrashLooping` (`kube_pod_container_status_restarts_total` increase > `2` in `15m` for `1m`)
   - `OpsFlowReplicaMismatch` (desired minus available replicas > `0` for `3m`)
   - `OpsFlowPVCStorageHigh` (PVC used/capacity > `0.85` for `5m`)

## 5. Verification Record (27 Nov 2026)

- **All 8 rules evaluated via Grafana API:** `State: inactive` (`Normal`), `Health: ok`.
- **End-to-End Email Cycles Verified:** `[FIRING]` and `[RESOLVED]` email delivery confirmed for `OpsFlowReplicaMismatch`, `OpsFlowHighLatencyP95`, and `OpsFlowPodCrashLooping`.
