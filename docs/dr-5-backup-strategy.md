# DR-5: Backup Method, Schedule, and Storage Location

- **Status:** Accepted
- **Date:** 2026-11-27
- **Work Item:** D5-03 (`#658216` / `#658217`)
- **Team:** T06 Vega (`nexora-opsflow-vega`)

## 1. Context

OpsFlow v1.0 runs a single-replica MySQL 8.4 StatefulSet (`mysql-0`) backed by a 2 GiB `local-path` PersistentVolumeClaim on a single-node K3s cluster (`t3a.medium`, `us-east-2a`). Because EBS storage is attached to a single EC2 instance in one Availability Zone, an instance failure, accidental volume deletion, or logical data corruption (such as an accidental `DROP` or bad migration) could destroy production order and inventory records.

Per the Project Handbook (Sections 3.6, 3.7, and 10.2) and AWS Usage Guidelines (Sections 1.4, 4.1, and 5.1), Nexora requires an automated, off-instance backup strategy that:
- Uses only AWS-permitted services within the $10 team budget (no Amazon RDS or AWS Backup).
- Stores zero static AWS access keys on the EC2 instance or in Kubernetes Secrets.
- Defines an explicit Recovery Point Objective (RPO) and is verified through a controlled restore test.

## 2. Options Considered

| Option | Backup Method | Storage Location | Pros | Cons / Why Rejected |
| :--- | :--- | :--- | :--- | :--- |
| **A. Kubernetes `CronJob` (`mysqldump`) + Amazon S3 (Selected)** | Logical SQL dump (`--single-transaction`) compressed with `gzip -9`, uploaded via `amazon/aws-cli` using EC2 IAM instance profile | `s3://nexora-vega-backups-4821/prod/` (SSE-S3 AES256, versioned, 7-day lifecycle) | Off-instance durability (99.999999999%), zero static keys (IMDSv2), negligible cost (<$0.01/week), portable across rebuilds | Logical restore time scales with DB size; RPO bounded by cron interval (6 hours) |
| **B. AWS EBS Volume Snapshots** | Scheduled or scripted `aws ec2 create-snapshot` of the root/data EBS volume | AWS EBS Snapshots (`us-east-2`) | Fast block-level recovery | Captures entire OS + cluster disk rather than clean schema/data; requires manual snapshot cleanup and higher incremental storage cost |
| **C. Local Host Cron + Disk Dump** | Host-level `cron` writing `.sql.gz` to `/var/backups` on the EC2 root volume | Local EC2 EBS disk | Simple setup | Fails the off-instance requirement—if the EC2 instance or EBS volume is lost, backups are lost with it |

## 3. Decision

1. **Backup Method:** Run a declarative Kubernetes `CronJob` (`mysql-s3-backup` in namespace `opsflow-prod`, defined in `k8s/prod/11-mysql-backup-cronjob.yaml`) using a two-stage pod:
   - **Stage 1 (`mysqldump` initContainer, `mysql:8.4`):** Connects cluster-internally to `mysql.opsflow-prod.svc.cluster.local:3306` using `secret/mysql-credentials`, executes `mysqldump --single-transaction --routines --triggers --no-tablespaces opsflow | gzip -9` to a temporary file (`${FILE}.tmp`), validates archive integrity (`gzip -t`) and footer completeness (`Dump completed`), and atomically renames the file into `/backup`.
   - **Stage 2 (`s3-upload` container, `amazon/aws-cli:2.22.0`):** Uses `hostNetwork: true` and `dnsPolicy: ClusterFirstWithHostNet` to authenticate via the EC2 instance profile (`nexora-vega-ec2`) over IMDSv2 (hop limit 1) and uploads the verified `.sql.gz` archive to `s3://nexora-vega-backups-4821/prod/`.
2. **Schedule & RPO:** Scheduled every 6 hours (`0 */6 * * *` UTC) with `concurrencyPolicy: Forbid` and `activeDeadlineSeconds: 600`, establishing a maximum scheduled **RPO of 6 hours** (and `0` data loss for pod restarts via PVC persistence). Operators can also trigger an on-demand backup before risky changes (`kubectl create job --from=cronjob/mysql-s3-backup <name> -n opsflow-prod`).
3. **Storage Location & Lifecycle:** Stored in Terraform-managed S3 bucket `nexora-vega-backups-4821` (`terraform/prod/s3_backups.tf`) with `AES256` default encryption, bucket versioning, public access blocked, and a 7-day lifecycle expiration rule (`expire-old-dumps`).

## 4. Consequences

- **Positive:**
  - Backups survive complete EC2 termination and are immediately available during the Day 5 timed rebuild (`D5-04.2`).
  - Zero AWS access keys exist on the server, in Git, or in Kubernetes Secrets; `nexora-vega-ec2` is scoped strictly to `s3:PutObject`, `s3:GetObject`, and `s3:ListBucket` on `arn:aws:s3:::nexora-vega-backups-4821/*`.
  - Corrupted or partial dumps are caught by `gzip -t` and `"Dump completed"` verification before upload.
- **Trade-offs & Mitigations:**
  - Up to 6 hours of transactional orders could be lost in a catastrophic host failure between scheduled runs; mitigated by running an on-demand backup job prior to schema migrations or major releases.
  - Because `hostNetwork: true` is used to reach IMDSv2 (`http_put_response_hop_limit = 1`), the job pod enforces tight CPU/memory limits (`500m` / `256Mi`) and `emptyDir` `sizeLimit: 500Mi`.

## 5. Verification Evidence

- **Terraform Apply (`2026-11-27`):** `Apply complete! Resources: 5 added, 1 changed, 0 destroyed.` (`backup_bucket = "nexora-vega-backups-4821"`).
- **Manual Backup Job (`manual-backup-1`, `2026-11-27T04:07:37Z`):**
  - Container output: `-rw-r--r-- 1 root root 2.9K Nov 27 04:07 /backup/opsflow-prod-20261127T040737Z.sql.gz`
  - S3 verification (`aws s3 ls s3://nexora-vega-backups-4821/prod/`): `2026-11-27 04:07:41       2891 opsflow-prod-20261127T040737Z.sql.gz`
- **Controlled Restore Test:** Documented in `docs/backup-restore-record.md` (`D5-03.2` / `#658217`).
