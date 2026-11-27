# Production Hardening Roadmap — Nexora OpsFlow v1.0 (Team T06 Vega)

**Prepared by:** Adnan Sarkar (`D5-04.3`, Redmine `#658221`)  
**Date:** 27 November 2026

---

## 1. Current Platform Baseline (Single-Node PoC)

To stay within the $10 engagement budget, PROD currently runs on a single `t3a.medium` EC2 instance (`i-0884607df9861ef37`, `us-east-2a`) hosting K3s (`v1.37.2+k3s1`), Traefik Ingress, 2× `opsflow-frontend`, 2× `opsflow-backend`, and 1× `mysql-0` StatefulSet on `local-path` EBS-backed storage, with off-instance S3 backups (`s3://nexora-vega-backups-4821/prod/`).

### Measured Resilience Baseline (RTO / RPO)

| Failure / Recovery Scenario                                        | Measured RTO                           | Measured RPO                           | Reference                       |
| ------------------------------------------------------------------ | -------------------------------------- | -------------------------------------- | ------------------------------- |
| **Backend Pod Kill** (2 replicas, `maxUnavailable: 0`)             | **7 s**                                | 0 (stateless)                          | `docs/resilience-test-log.md`   |
| **MySQL Pod Restart** (StatefulSet + EBS PVC)                      | **15 s**                               | 0 (EBS persisted)                      | `docs/resilience-test-log.md`   |
| **EC2 Instance Reboot** (auto-recovery, zero manual steps)         | **65.8 s**                             | 0 (EBS persisted)                      | `docs/resilience-test-log.md`   |
| **MySQL Restore from S3** (`opsflow-prod-*.sql.gz`)                | **1 s** (DB import)                    | **<= 6 hours** (`0 */6 * * *` CronJob) | `docs/backup-restore-record.md` |
| **Full Infrastructure Rebuild** (Terraform + Runbook + S3 Restore) | **~19 min active** (45 min wall-clock) | **<= 6 hours** (S3 CronJob)            | `docs/timed-rebuild-record.md`  |

---

## 2. Known Single Points of Failure (SPOFs)

1. **Single EC2 Instance & Single Availability Zone (`us-east-2a`):** An AZ outage or instance replacement takes the entire cluster offline until `ec2:recover` or Terraform rebuild completes.
2. **Single-Node K3s Control Plane:** No multi-node scheduling; if the node reboots, both frontend/backend pods are temporarily unreachable (~66 s).
3. **Single MySQL Pod (`replicas: 1`) on Single-AZ Storage:** No automated read-replica or Multi-AZ synchronous failover; up to 6 hours of RPO between scheduled S3 dumps.
4. **HTTP-Only Ingress (`:80`) Without Load Balancer or TLS:** Traffic hits the EC2 Elastic IP (`3.19.44.99:80`) directly via office `/32` SG rule; no DNS/Route 53, HTTPS/ACM termination, or WAF.
5. **Local DEV VM Jenkins & Monitoring:** Jenkins (`opsflow-vega-ci`) and Prometheus/Grafana run on an engineer's VirtualBox VM rather than a shared HA runner/monitoring host, and SSH port 22 is still used instead of SSM Session Manager.

---

## 3. Target High-Availability (HA) Architecture (Future State)

See **`docs/architecture-v2-future-state.png`**:

1. **Edge, DNS & TLS:** **Route 53** + **AWS WAF** + **Application Load Balancer (ALB)** across 2 Availability Zones (`us-east-2a`, `us-east-2b`) with **ACM TLS (HTTPS 443)**.
2. **Compute & Kubernetes:** **2+ worker nodes (`t3a.medium`) across 2 AZs** in **private subnets** behind the ALB, running `Frontend ×2+` & `Backend ×2+` spread across AZs.
3. **Database:** **Amazon RDS for MySQL (Multi-AZ)** in isolated **private DB subnets** (primary + synchronous standby) with automated snapshots + cross-region S3 backups (RPO < 5 min, automated failover ~60–120 s).
4. **Networking & Access:** Public subnets (`10.16.1.0/24`, `10.16.2.0/24`) for ALB + NAT Gateways; private app & data subnets with **AWS Systems Manager (SSM) Session Manager** (closing SSH port 22) and **AWS Secrets Manager** (no static credentials).
5. **Observability & CI/CD:** HA Prometheus + Alertmanager + Grafana outside the app cluster, CloudWatch + **SNS notifications** (email/Slack), and OIDC-based CI/CD.

---

## 4. Estimated Monthly AWS Cost (Target HA vs. Current PoC, `us-east-2`)

| AWS Service                                       | Target HA Sizing                                | Est. Monthly Cost (USD)             |
| ------------------------------------------------- | ----------------------------------------------- | ----------------------------------- |
| **Route 53 + WAF + ALB + ACM**                    | 1 hosted zone, WAF web ACL, 1 ALB, free ACM TLS | ~\$28.00                            |
| **Compute (2× EC2 App Nodes)**                    | 2× `t3a.medium` (`$0.0376/hr` × 730h)           | ~\$54.90                            |
| **Amazon RDS MySQL (Multi-AZ)**                   | `db.t4g.micro` Multi-AZ + 20 GiB gp3            | ~\$31.00                            |
| **NAT Gateways (2 AZs)**                          | 2 NAT Gateways + ~20 GB/mo data                 | ~\$66.00                            |
| **S3 / Secrets Manager / CloudWatch / SNS / ECR** | Backups, secrets, 3–7 day logs, SNS             | ~\$6.00                             |
| **Total Estimated HA Monthly Spend**              | **Multi-AZ HA Target (K3s/ASG)**                | **~\$186 / mo** _(+\$73/mo if EKS)_ |

---

## 5. Phased Hardening Plan

- **Phase 1 (Immediate Pre-Go-Live):** Add Route 53 + ALB + ACM HTTPS (`443`) + WAF, attach SNS email/Slack notifications to CloudWatch alarms, and enable SSM Session Manager to close SSH port 22.
- **Phase 2 (Short-Term HA):** Migrate MySQL to Multi-AZ RDS in private DB subnets and spread app nodes across 2 AZs in private app subnets behind NAT Gateways.
- **Phase 3 (Enterprise Scale):** Adopt AWS Secrets Manager, HA Prometheus/Alertmanager, and OIDC-based CI/CD runners.
