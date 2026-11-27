# Nexora OpsFlow Operations Runbook (Team T06 Vega)

- **DEV VM:** `nexora-vega-dev` (`192.168.56.10`, K3s + Jenkins `[http://192.168.56.10:8080](http://192.168.56.10:8080)`)
- **PROD EC2:** `nexora-vega-prod-node` (`i-0832faf1bebf1a3f9`, Elastic IP `3.19.44.99`, region `us-east-2`)
- **PROD Namespace:** `opsflow-prod`
- **DEV Namespace:** `opsflow-dev`
- **AWS CLI Profile:** `nexora`

---

## 1. Start Procedures

### Start DEV Environment

From the Vagrant directory (`C:\Team Project`) in PowerShell:

```powershell
vagrant up
vagrant ssh -c "sudo systemctl status k3s jenkins --no-pager"
```

Verify DEV pods inside `vagrant ssh`:

```bash
sudo k3s kubectl -n opsflow-dev get pods -o wide
```

### Start PROD Environment

Start the PROD EC2 instance (Elastic IP `3.19.44.99` and EBS volumes remain attached):

```powershell
aws ec2 start-instances --instance-ids i-0832faf1bebf1a3f9 --profile nexora --region us-east-2
aws ec2 wait instance-running --instance-ids i-0832faf1bebf1a3f9 --profile nexora --region us-east-2
```

Wait ~60–90 seconds for K3s and pods to become Ready, then verify from PowerShell:

```powershell
curl.exe -fsS http://3.19.44.99/healthz
curl.exe -fsS http://3.19.44.99/api/version
```

---

## 2. Stop Procedures (Cost & Resource Management)

### Stop DEV Environment

From `C:\Team Project` in PowerShell:

```powershell
vagrant halt
```

### Stop PROD Environment (Outside Active Hours)

To stay within the $10 AWS budget, stop the PROD EC2 instance when not actively testing or demonstrating:

```powershell
aws ec2 stop-instances --instance-ids i-0832faf1bebf1a3f9 --profile nexora --region us-east-2
aws ec2 wait instance-stopped --instance-ids i-0832faf1bebf1a3f9 --profile nexora --region us-east-2
```

_(Do not run `terraform destroy` until final project clean-up on Tuesday 1 December.)_

---

## 3. Release Procedure (`v1.0.x` Promotion to PROD)

1. **Merge to `main`:** All changes enter `main` via reviewed Pull Requests using **Create a merge commit** (never squash).
2. **Automatic DEV & ECR Pipeline (Stages 1–7):** Jenkins job `opsflow-vega-ci` polls `main` every 2 minutes, runs backend tests (`node:20-alpine`), builds both images tagged `<GIT_SHA>`, enforces the Trivy `HIGH,CRITICAL` gate, deploys and smoke-tests DEV (`opsflow-dev`), and pushes verified images to Amazon ECR.
3. **Create & Push Release Tag:**
   ```powershell
   git checkout main
   git pull origin main
   git tag -a v1.0.x -m "Release v1.0.x: promote verified OpsFlow images to PROD"
   git push origin v1.0.x
   ```
4. **Trigger & Approve PROD Promotion (Stages 8–10):**
   - In Jenkins (`[http://192.168.56.10:8080/job/opsflow-vega-ci/](http://192.168.56.10:8080/job/opsflow-vega-ci/)`), if tagging an already-built `main` commit, click **Build with Parameters** and enter `RELEASE_TAG=v1.0.x`.
   - At **Stage 8 (`Approve PROD Release`)**, verify the tag and click **Deploy to PROD**.
   - **Stage 9** updates `opsflow-backend` and `opsflow-frontend` in `opsflow-prod` using the scoped `k3s-prod-kubeconfig` credential (`jenkins-deployer` ServiceAccount) and the exact ECR `<GIT_SHA>` digest.
   - **Stage 10** verifies PROD pods, checks `[http://3.19.44.99](http://3.19.44.99)` endpoints, and prints DEV vs. PROD image digests.

---

## 4. Quick Verification & Rollback Checks

- **Verify PROD endpoints:**
  ```powershell
  curl.exe -fsS http://3.19.44.99/healthz
  curl.exe -fsS http://3.19.44.99/api/version
  curl.exe -fsS "http://3.19.44.99/api/products?limit=2"
  ```
- **Rollback a bad PROD deployment (on PROD node):**
  ```bash
  sudo k3s kubectl -n opsflow-prod rollout undo deployment/opsflow-backend
  sudo k3s kubectl -n opsflow-prod rollout undo deployment/opsflow-frontend
  ```

---

## 5. Full PROD Rebuild & S3 Data Restore (`D5-04.2`)

1. **Preserve S3 Backup:** Before `terraform destroy`, download the latest dump from `s3://nexora-vega-backups-4821/prod/` locally (or target compute only via `terraform destroy -target=aws_instance.prod`). Re-upload the dump to the new bucket after `terraform apply` if full destroy was run.
2. **Rebuild Infrastructure:** Run `cd terraform/prod && terraform apply -auto-approve` and wait ~90s for `user-data.sh.tftpl` to install K3s (`Ready`) and CloudWatch Agent (K3s uses native ECR auth via the `nexora-vega-ec2` IAM role automatically).
3. **Deploy Workloads:** Run `ssh -i ~/.ssh/nexora-vega-prod-tanvir ubuntu@<NEW_PUBLIC_IP> "bash -s" < scripts/aws/deploy-prod.sh`, then update `k3s-prod-kubeconfig` in Jenkins with `<NEW_PUBLIC_IP>`.
4. **Restore MySQL from S3:** Scale `deployment/opsflow-backend` to `0`, stream `aws s3 cp s3://nexora-vega-backups-4821/prod/<dump>.sql.gz - | gunzip` into `mysql-0` (`opsflow` DB), then scale `opsflow-backend` back to `2`.
5. **Re-apply Monitoring:** Update `<NEW_PUBLIC_IP>` in the monitoring TLS cert and Prometheus config, then run `monitoring/scripts/deploy-prod.ps1`.

> **Note (`CORS_ORIGINS`):** `scripts/aws/deploy-prod.sh` automatically patches `CORS_ORIGINS=http://<NEW_PUBLIC_IP>` on `opsflow-backend-config` from IMDSv2 before starting `opsflow-backend`. If you ever re-apply `k8s/prod/02-backend-configmap.yaml` manually, re-patch `CORS_ORIGINS` and run `kubectl rollout restart deploy/opsflow-backend -n opsflow-prod`, then verify a browser `POST` (create order) at `http://<NEW_PUBLIC_IP>`.
