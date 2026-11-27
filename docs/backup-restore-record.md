# Backup and Restore Record â€” OpsFlow PROD— OpsFlow PROD

- **Date:** 2026-11-27
- **Engineer:** Tanvir Hasanat (Team T06 Vega)
- **Work Items:** D5-03 (`#658216`, `#658217`)
- **Decision Record:** `docs/dr-5-backup-strategy.md`

## 1. Recovery Objectives (RPO & RTO)

| Metric | Measured / Target Value | Basis |
| :--- | :--- | :--- |
| **Scheduled RPO** | **<= 6 hours** (`0 */6 * * *` UTC) | Automated `mysql-s3-backup` Kubernetes `CronJob` uploading compressed dumps to `s3://nexora-vega-backups-4821/prod/` (0 data loss on pod restarts via `local-path` PVC) |
| **Database Restore RTO** | **1 second** (`RESTORE_DURATION_SECONDS=1`) | Measured end-to-end decompression and SQL import of `opsflow-prod-20261127T040737Z.sql.gz` (`2,891` bytes) into `mysql-0` |

## 2. Backup Execution Evidence (`D5-03.1` / `#658216`)

- **Backup Bucket:** `s3://nexora-vega-backups-4821/prod/` (`us-east-2`, SSE-S3 `AES256`, versioned, 7-day lifecycle expiration)
- **Authentication:** EC2 IAM Instance Profile `nexora-vega-ec2` via IMDSv2 (zero static keys stored on server or in Kubernetes Secrets)
- **Backup Artifact Verified:**
  - `2026-11-27 04:07:41       2891 opsflow-prod-20261127T040737Z.sql.gz`

## 3. Controlled Restore Test (`D5-03.2` / `#658217`)

### Test Procedure
To verify backup integrity without impacting live production traffic in the `opsflow` schema, a one-off Kubernetes Job (`mysql-s3-restore-test` in `opsflow-prod`) executed the following steps:
1. Downloaded `s3://nexora-vega-backups-4821/prod/opsflow-prod-20261127T040737Z.sql.gz` using `amazon/aws-cli:2.22.0` (`nexora-vega-ec2` IAM role).
2. Validated archive integrity with `gzip -t`.
3. Created an isolated verification schema (`opsflow_restore_verify`) on `mysql.opsflow-prod.svc.cluster.local:3306`.
4. Restored the compressed dump (`gunzip -c /restore/dump.sql.gz | mysql ... opsflow_restore_verify`) and measured elapsed wall-clock seconds.
5. Queried restored table structure, exact row counts, and sample product records.
6. Dropped `opsflow_restore_verify` and deleted the temporary verification Job.

### Verification Output
- Job status: `job.batch/mysql-s3-restore-test condition met` (`RESTORE_DURATION_SECONDS=1`)
- Archive size: `2.9K` (`/restore/dump.sql.gz`)
- Restored tables: `products` (`12` rows), `orders` (`17` rows), `order_items` (`20` rows), `order_events` (`8` rows)
- Sample restored product rows (`opsflow_restore_verify.products`):
  - `1 | TEC-KEY-001 | Wireless Mechanical Keyboard | Accessories | 89.00 | stock_qty=46 | reorder_level=12`
  - `2 | HOM-LMP-002 | Ambient Desk Lamp | Workspace | 49.00 | stock_qty=8 | reorder_level=12`
  - `3 | TEC-MOU-003 | Ergonomic Wireless Mouse | Accessories | 39.00 | stock_qty=75 | reorder_level=15`
  - `4 | TEC-HUB-004 | 7-in-1 USB-C Hub | Electronics | 65.00 | stock_qty=0 | reorder_level=10`
  - `5 | AUD-HED-005 | Studio Wireless Headphones | Audio | 149.00 | stock_qty=6 | reorder_level=8`

## 4. Full Disaster Recovery Restore Procedure (Runbook Reference)

If `mysql-0` data is lost or a clean cluster rebuild (`D5-04.2`) is executed:
1. Ensure `statefulset/mysql` is `1/1 Ready` in `opsflow-prod`.
2. Identify the latest dump in `s3://nexora-vega-backups-4821/prod/` via `aws s3 ls s3://nexora-vega-backups-4821/prod/`.
3. Scale `deployment/opsflow-backend` to `0` replicas (`kubectl scale deployment/opsflow-backend -n opsflow-prod --replicas=0`) to prevent concurrent writes during restore.
4. Stream the S3 dump into the target `opsflow` database (`aws s3 cp s3://nexora-vega-backups-4821/prod/<dump>.sql.gz - | gunzip | mysql -h mysql.opsflow-prod.svc.cluster.local -u root -p"$MYSQL_ROOT_PASSWORD" opsflow`).
5. Scale `deployment/opsflow-backend` back to `2` replicas and verify `/api/health` and `/api/products`.
