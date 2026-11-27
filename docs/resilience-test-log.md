# PROD Resilience Test Log — Nexora OpsFlow v1.0 (Team T06 Vega)

- **Ticket:** `D5-04.1` (Redmine `#658219`)
- **Date:** 27 November 2026
- **Environment:** PROD (`i-0832faf1bebf1a3f9`, `[http://3.19.44.99](http://3.19.44.99)`, namespace `opsflow-prod`)

---

## Summary of Measured RTO & RPO

| Test # | Failure Scenario        | Target                             | Measured RTO | RPO | Result                                      |
| ------ | ----------------------- | ---------------------------------- | ------------ | --- | ------------------------------------------- |
| **1**  | **Backend Pod Kill**    | `opsflow-backend-7f99ffcb79-j7h4m` | **7 s**      | 0   | Pass (2nd replica kept serving)             |
| **2**  | **MySQL Pod Restart**   | `mysql-0` (StatefulSet + EBS PVC)  | **15 s**     | 0   | Pass (order `OF-MWYFU7HQ-4D6627` persisted) |
| **3**  | **EC2 Instance Reboot** | `i-0832faf1bebf1a3f9`              | **65.8 s**   | 0   | Pass (auto-recovered, 0 manual steps)       |

---

## Test 1: Backend Pod Kill (Zero-Downtime Self-Healing)

- **Command run on PROD:**
  ```bash
  t0=$(date +%s)
  POD=$(sudo k3s kubectl -n opsflow-prod get pod -l app=opsflow-backend -o jsonpath="{.items[0].metadata.name}")
  echo "Killing $POD"
  sudo k3s kubectl -n opsflow-prod delete pod "$POD"
  sudo k3s kubectl -n opsflow-prod rollout status deployment/opsflow-backend --timeout=120s
  echo "Pod-kill RTO: $(($(date +%s)-t0))s"
  ```
- **Observed Output:**
  ```text
  Killing opsflow-backend-7f99ffcb79-j7h4m
  pod "opsflow-backend-7f99ffcb79-j7h4m" deleted from opsflow-prod namespace
  Waiting for deployment "opsflow-backend" rollout to finish: 1 of 2 updated replicas are available...
  deployment "opsflow-backend" successfully rolled out
  Pod-kill RTO: 7s
  ```

---

## Test 2: MySQL Pod Restart & Order Persistence

- **Pre-check:** Created live order `OF-MWYFU7HQ-4D6627` (`Resilience Test`, `$58.00`) on `[http://3.19.44.99](http://3.19.44.99)`.
- **Command run on PROD:**
  ```bash
  t0=$(date +%s)
  sudo k3s kubectl -n opsflow-prod delete pod mysql-0
  sudo k3s kubectl -n opsflow-prod rollout status statefulset/mysql --timeout=180s
  echo "MySQL-restart RTO: $(($(date +%s)-t0))s"
  ```
- **Observed Output:**
  ```text
  pod "mysql-0" deleted from opsflow-prod namespace
  Waiting for 1 pods to be ready...
  partitioned roll out complete: 1 new pods have been updated...
  MySQL-restart RTO: 15s
  ```
- **Post-check:** Refreshed `[http://3.19.44.99](http://3.19.44.99)`, order `OF-MWYFU7HQ-4D6627` remained intact on EBS-backed storage and backend reconnected automatically.

---

## Test 3: EC2 Instance Reboot (Automatic Recovery)

- **Command run from PowerShell (09:37:59):**
  ```powershell
  aws ec2 reboot-instances --instance-ids i-0832faf1bebf1a3f9 --profile nexora --region us-east-2
  ```
  Polled `[http://3.19.44.99/api/version](http://3.19.44.99/api/version)` with a 3s timeout and 3s interval (~6s per check).
- **Observed Output:**
  ```text
  [09:37:59] Rebooting PROD EC2 i-0832faf1bebf1a3f9...
  [09:38:19] Waiting for PROD recovery...
  [09:38:25] Waiting for PROD recovery...
  [09:38:31] Waiting for PROD recovery...
  [09:38:37] Waiting for PROD recovery...
  [09:38:43] Waiting for PROD recovery...
  [09:38:49] Waiting for PROD recovery...
  [09:38:55] Waiting for PROD recovery...
  [09:39:01] Waiting for PROD recovery...
  [09:39:04] RECOVERED! Response: {"service":"opsflow-api","version":"1.0.0","environment":"PROD"} | Measured RTO: 65.8s
  ```
