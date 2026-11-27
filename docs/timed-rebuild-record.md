# Timed PROD Rebuild Record — Nexora OpsFlow v1.0 (Team T06 Vega)

- **Ticket:** `D5-04.2` (Redmine `#658220`)
- **Date:** 27 November 2026
- **Runbook Followed:** `docs/runbook.md` (Section 5) — executed by Tanvir Hasanat (not the runbook author) & Adnan Sarkar
- **Old Instance:** `i-0832faf1bebf1a3f9` → **New Instance:** `i-0884607df9861ef37` (`t3a.medium`, `3.19.44.99`)

---

## Timed Rebuild Breakdown

| Phase | Step                                                                                                                    | Start      | End         | Duration    |
| ----- | ----------------------------------------------------------------------------------------------------------------------- | ---------- | ----------- | ----------- |
| **1** | `terraform destroy -target=aws_instance.prod` (compute + root EBS + alarms)                                             | `14:14:09` | `14:14:54`  | **45 s**    |
| **2** | `terraform apply` (EC2 `i-0884607df9861ef37`, EIP `3.19.44.99`, CW alarms)                                              | `14:16:10` | `14:16:47`  | **37.4 s**  |
| **3** | `user-data.sh.tftpl` bootstrap (K3s `v1.37.2+k3s1` + CloudWatch Agent)                                                  | `14:16:47` | `~14:18:20` | **~93 s**   |
| **4** | `scripts/aws/deploy-prod.sh` + S3 MySQL restore (`opsflow-prod-20261127T060000Z.sql.gz`) + `k3s-prod-kubeconfig` update | `~14:40`   | `14:54`     | **~14 min** |
| **5** | Verification (`curl` health/version/products + live browser order `POST`)                                               | `14:56`    | `14:59`     | **3 min**   |

- **Active Rebuild Time (IaC + Bootstrap + Deploy + Restore + Verify):** **~19 min** _(45 min total wall-clock including team handoffs: `14:14:09` → `14:59:04`)_

---

## Verification Evidence

1. **Infrastructure:** `Apply complete! Resources: 4 added, 0 changed, 0 destroyed.` (`i-0884607df9861ef37`, `3.19.44.99`).
2. **Database Restore:** Restored `opsflow-prod-20261127T060000Z.sql.gz` from `s3://nexora-vega-backups-4821/prod/` — verified all 4 tables (`products: 12`, `orders: 17`, `order_items: 20`, `order_events: 21`).
3. **Endpoints & CORS:**
   - `[http://3.19.44.99/healthz](http://3.19.44.99/healthz)` → `ok`
   - `[http://3.19.44.99/api/version](http://3.19.44.99/api/version)` → `{"service":"opsflow-api","version":"1.0.0","environment":"PROD"}`
   - Browser `POST` test order created cleanly on `[http://3.19.44.99](http://3.19.44.99)` (proving IMDSv2 `CORS_ORIGINS` patch worked).
4. **Jenkins Access:** Updated `k3s-prod-kubeconfig` in Jenkins Credentials (`k3s-prod-kubeconfig` Secret file) with new cluster CA and `jenkins-deployer` token.
