# Release Record — Nexora OpsFlow v1.0 (`v1.0-prr`)

- **Team:** Team T06 Vega (Adnan Sarkar, Ramiza Rahman Parsha, Tanvir Hasanat)
- **Repository:** [https://github.com/tanvirh47/nexora-opsflow-vega](https://github.com/tanvirh47/nexora-opsflow-vega) (private)
- **Release Tag:** `v1.0-prr` (tagged on `main` at release freeze)
- **Freeze Date / Time:** Friday, 27 November 2026, 16:30 (Day 5 cut-off)
- **Pre-Release Base Commit:** `e621abd` (`v1.0-prr` points to the merge commit of this `RELEASE.md` PR on `main`)

---

## 1. Environment Status

### Production (PROD)

- **Entry Point:** [http://3.19.44.99](http://3.19.44.99) (Elastic IP `nexora-vega-prod-eip`, restricted to office `/32` CIDR `119.148.18.62/32`)
- **Infrastructure:** AWS `us-east-2` (`vpc-022f4c220d81f86ab`), `t3a.medium` EC2 (`i-0884607df9861ef37`), 30 GiB encrypted `gp3` EBS, K3s `v1.37.2+k3s1`
- **Status:** **Live & Verified** (`opsflow-prod` namespace: 2× `opsflow-frontend`, 2× `opsflow-backend`, 1× `mysql-0` StatefulSet on EBS PVC, `mysql-s3-backup` CronJob `0 */6 * * *` UTC)
- **Observability:** CloudWatch Log Group `/nexora/vega/opsflow-prod-backend` (3-day retention), CloudWatch Alarms `nexora-vega-ec2-recover` & `nexora-vega-prod-high-cpu` (`OK`), plus Prometheus/Grafana scraping from DEV VM (`DR-4`)

### Development (DEV)

- **Infrastructure:** Local Vagrant VM (`nexora-vega-dev`, K3s `v1.37.2+k3s1`, namespace `opsflow-dev`)
- **CI/CD & Monitoring:** Jenkins ([http://192.168.56.10:8080/job/opsflow-vega-ci/](http://192.168.56.10:8080/job/opsflow-vega-ci/)), Prometheus & Grafana (`Nexora OpsFlow — Team Vega` dashboard comparing DEV and PROD)
- **Status:** **Healthy & Green** (Trivy `HIGH,CRITICAL` gate enforced; Build #32+ green)

---

## 2. Deployed PROD Image Digests

| Service      | Image Repository (`us-east-2` ECR)                                                                                                                 | Tag       | Immutable Digest                                                          |
| ------------ | -------------------------------------------------------------------------------------------------------------------------------------------------- | --------- | ------------------------------------------------------------------------- |
| **Backend**  | `[072262450408.dkr.ecr.us-east-2.amazonaws.com/opsflow-vega-backend](https://072262450408.dkr.ecr.us-east-2.amazonaws.com/opsflow-vega-backend)`   | `5c1fa3b` | `sha256:afa70e4df90635ff67f50ff4b1fb1f865b7cebb52fcfea2a8f4f52437757391b` |
| **Frontend** | `[072262450408.dkr.ecr.us-east-2.amazonaws.com/opsflow-vega-frontend](https://072262450408.dkr.ecr.us-east-2.amazonaws.com/opsflow-vega-frontend)` | `5c1fa3b` | `sha256:6572a6fba0ddc014fe48e7aa62fd082c2ed733166755550d30fd525d3790322e` |

---

## 3. Measured Resilience (RTO & RPO)

| Scenario                                                                              | Measured RTO                             | Measured RPO                                            | Evidence                        |
| ------------------------------------------------------------------------------------- | ---------------------------------------- | ------------------------------------------------------- | ------------------------------- |
| **Backend Pod Kill** (2 replicas, `maxUnavailable: 0`)                                | **7 s**                                  | **0** (stateless)                                       | `docs/resilience-test-log.md`   |
| **MySQL Pod Restart** (StatefulSet + EBS PVC)                                         | **15 s**                                 | **0** (EBS persisted)                                   | `docs/resilience-test-log.md`   |
| **EC2 Instance Reboot** (zero manual steps)                                           | **65.8 s**                               | **0** (EBS persisted)                                   | `docs/resilience-test-log.md`   |
| **MySQL Restore from S3** (`opsflow-prod-20261127T040737Z.sql.gz`)                    | **1 s**                                  | **<= 6 hours** (`0 */6 * * *` UTC)                      | `docs/backup-restore-record.md` |
| **Full Infrastructure Rebuild** (`terraform destroy` → `apply` + deploy + S3 restore) | **~19 min active** (`45 min` wall-clock) | **<= 6 hours** (`opsflow-prod-20261127T060000Z.sql.gz`) | `docs/timed-rebuild-record.md`  |

---

## 3a. Release, Rollback & Alerting Evidence

| Check                                                                                       | Result                                                                                                                                                       | Evidence                    |
| ------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------- |
| **Zero-downtime release + scaling** (rolling update `b563b90` → `c768c96`, scale 2 → 4 → 2) | **0 failed of 2,349** user requests after the preStop fix (the first release run caught 2 failed requests → root cause found and fixed with a preStop pause) | `docs/rollback-record.md`   |
| **Bad release rolled back** (`DB_HOST` misconfiguration)                                    | Detected in **91 s** (new pod never Ready, received no traffic); rollback **< 1 s**; **0 failed of 1,876** user requests                                     | `docs/rollback-record.md`   |
| **Availability alert `OpsFlowDown`** (DEV test)                                             | Fired **+74 s** after the outage started, resolved **+60 s** after recovery                                                                                  | `docs/alert-test-record.md` |
| **Dashboard** "Nexora OpsFlow — Team Vega"                                                  | Compares DEV and PROD from real collected metrics (team/env labels on every series)                                                                          | Grafana · Redmine `#658210` |

---

## 4. AWS Spend & Budget Status

- **Engagement Budget:** `$10.00` (Tue 24 Nov 14:00 → Tue 1 Dec 12:00)
- **Spend to Date (Fri 27 Nov 16:30 freeze):** **≈ `$1.41`** (`docs/cost-record.md`)
- **Projected Total to Tue 1 Dec:** **≈ `$4.15`** (with weekend EC2 stop after freeze) / **≈ `$6.35`** (non-stop)
- **Status:** **Well within budget**

---

## 5. Known Issues & Next Steps

1. **Single-AZ PoC Topology:** PROD runs on a single `t3a.medium` EC2 instance (`us-east-2a`) and single `mysql-0` pod. Next step: migrate to Multi-AZ EKS/ASG + Multi-AZ Amazon RDS (`docs/hardening-roadmap.md`).
2. **HTTP-Only Ingress (`:80`):** Traffic uses HTTP on EIP `3.19.44.99` restricted to office `/32` CIDR. Next step: add ALB + ACM TLS (`443`) + WAF.
3. **Local DEV VM CI/CD & Monitoring:** Jenkins and Prometheus/Grafana run on the local VirtualBox VM. Next step: move to a shared HA runner (with GitHub Actions OIDC) and dedicated HA monitoring host.
4. **Manual Post-Terraform Steps:** Running `scripts/aws/deploy-prod.sh`, S3 restore, and rotating `k3s-prod-kubeconfig` after `terraform apply` currently require manual execution by an engineer with SSH access. Next step: automate via Ansible or `user-data` bootstrap.
5. **Alerts Have No Notification Channel:** `OpsFlowDown` fires in Prometheus/Grafana only (no Alertmanager, SNS or email yet). Next step: route alerts to SNS/Slack (`docs/hardening-roadmap.md`, Phase 1).
6. **Monitoring Tied to the Elastic IP:** the PROD metrics certificate and the Prometheus federation target are pinned to `3.19.44.99`; an IP change requires `monitoring/scripts/make-secrets.sh --rotate` and a redeploy (`docs/dr-4-monitoring-connectivity.md`).
7. **SSH (Port 22) Instead of SSM:** engineer IAM users lack SSM permissions (ASM-14); port 22 is open to the office `/32` only, key-based, no root login. Next step: SSM Session Manager (`docs/hardening-roadmap.md`).

---

## 6. Release Freeze Confirmation (Team T06 Vega)

All team Day 5 PRs are merged to `main` and no further code, Terraform, pipeline, or documentation changes will be made after `v1.0-prr` (only start/stop operations via `docs/runbook.md`):

- **Adnan Sarkar:** Confirmed (Release & Resilience Owner)
- **Ramiza Rahman Parsha:** Confirmed (Observability & Rollback Owner)
- **Tanvir Hasanat:** Confirmed (Backup/Restore & PROD K3s Owner)
