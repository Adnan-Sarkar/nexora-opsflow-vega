# Individual Engineering Reflection — Tanvir Hasanat

- **Engineer:** Tanvir Hasanat (Team T06 Vega)
- **Redmine Ticket:** `#658224` (`D5-04.6`)
- **Date:** 27 November 2026

## 1. Key Contributions Across the Engagement

Over the five-day Nexora OpsFlow v1.0 delivery, I focused on repository setup, DEV Kubernetes workloads, Amazon ECR integration, and production backup and disaster recovery:

- **Repository Setup & Local DEV Kubernetes (`D1-01`, `D2-02`, `D2-03`):** Imported the OpsFlow repository, configured collaborator access and repository rules, and authored the `opsflow-dev` Kubernetes manifests (ConfigMaps, Secrets, liveness/readiness probes, resource limits, and MySQL 8.4 StatefulSet + PVC persistence verified across pod restarts).
- **CI Image Tagging, Trivy Gate & Amazon ECR (`D3-01`, `D3-05`):** Configured commit-SHA image tagging, enforced the Trivy `HIGH`/`CRITICAL` severity gate (`DR-2`), and provisioned the `opsflow-vega-backend` and `opsflow-vega-frontend` ECR repositories with lifecycle policies so PROD pulls images via the EC2 IAM instance profile without static keys.
- **PROD Promotion, Backup & Disaster Recovery (`D4-02`, `D5-03`, `D5-04.2`):** Implemented the `mysql-s3-backup` Kubernetes `CronJob` (`DR-5`) streaming compressed dumps to `s3://nexora-vega-backups-4821/prod/` via IMDSv2 (`<= 6 h` scheduled RPO), verified isolated schema restores (`1 s` DB restore RTO across all 4 tables), and executed the Day-5 PROD node timed rebuild (`i-0884607df9861ef37` on `3.19.44.99`) with full S3 data recovery.

## 2. Hardest Technical Problem Diagnosed & Resolved

The most challenging issue occurred during the **Day-5 PROD timed rebuild (`D5-04.2`)** when recreating the EC2 instance (`i-0884607df9861ef37`) ahead of the release freeze:

1. **Symptom:** After Terraform provisioned the replacement Ubuntu 24.04 EC2 node and applied the `opsflow-prod` manifests, `opsflow-backend` and `opsflow-frontend` entered `ImagePullBackOff` while `mysql-0` started cleanly.
2. **Diagnosis:** Inspecting pod events with `kubectl describe pod` revealed two compounding issues: the static manifest image tag (`:3b12a33`) had been pruned by the ECR lifecycle policy in favor of the active `main` release build (`:5c1fa3b`), and K3s required an explicit `ecr-secret` generated from the instance IAM role (`aws ecr get-login-password`), while Ubuntu 24.04 required installing AWS CLI v2 from the official bundle.
3. **Resolution:** I installed AWS CLI v2, generated `ecr-secret` using IMDSv2 IAM credentials without writing static keys to disk, updated the deployments and manifests to `:5c1fa3b`, streamed the latest S3 backup (`opsflow-prod-20261127T060000Z.sql.gz`) into the `opsflow` schema (`12` products, `17` orders, `20` order items, `21` order events), and generated a scoped `jenkins-deployer` kubeconfig locally without leaving any credentials on the server.

## 3. Engineering Takeaways

- **Eliminate Implicit Node & Tag Drift:** Pinning active release image tags in Kubernetes manifests and documenting bootstrap dependencies explicitly prevents fresh-node rebuilds from failing on pruned tags or missing CLI tooling.
- **IAM Roles & Off-Instance Backups Simplify Recovery:** Using IAM instance profiles for ECR and S3 alongside automated off-instance backups allowed full compute replacement and database restoration within minutes and well inside the $10 AWS budget.
