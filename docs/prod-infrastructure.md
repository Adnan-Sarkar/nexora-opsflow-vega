# PROD infrastructure on AWS — Team T06 Vega (runbook part 1)

Region **us-east-2 (Ohio)** · single AZ **us-east-2a** · everything built with Terraform (`terraform/`).
Redmine D3-03 (#657253) and D3-04 (#657257).

## What Terraform builds

| Layer | Resources (Name tag) | File | Ticket |
|---|---|---|---|
| State | S3 bucket `nexora-vega-tfstate-4821` (versioned, encrypted, private) | `terraform/bootstrap/` | D3-03.1 |
| Network | VPC `nexora-vega-prod-vpc` 10.16.0.0/16, public subnet `…-public-subnet` 10.16.1.0/24 (us-east-2a), IGW, route table; default SG locked | `network.tf` | D3-03.2 |
| Security | SG `nexora-vega-prod-sg`: HTTP 80 and SSH 22 from the office /32 only; 6443 and metrics closed until DR-3 / DR-4; no MySQL rule; egress all | `security.tf` | D3-03.3 / D3-04.1 |
| Identity | Role + instance profile `nexora-vega-ec2` (permissions boundary, `TeamName=vega`): ECR pull on `opsflow-vega-*`, logs to `/nexora/vega/*`, `CWAgent` metrics. No SSM permissions (access is SSH) | `iam.tf` | D3-03.3 |
| Compute | EC2 `nexora-vega-prod-node` (t3a.medium, standard credits, IMDSv2), 30 GiB gp3 encrypted root (delete on termination), Elastic IP `nexora-vega-prod-eip`, key pair `nexora-vega-prod-key`; K3s v1.37.2+k3s1 installed by user data | `ec2.tf`, `templates/user-data.sh.tftpl` | D3-04.1 |
| Registry | Private ECR repositories `opsflow-vega-backend` and `opsflow-vega-frontend` (`MUTABLE`, scan-on-push, keep last 10 images lifecycle policy) | `ecr.tf` | D3-05.1 |

Tags on everything (provider `default_tags`): `Team=t06-vega`, `Project=nexora-opsflow`, `Environment=prod`,
`Owner`, `ManagedBy=terraform`; IAM also `TeamName=vega`.

Current values: instance `i-0832faf1bebf1a3f9`, Elastic IP **3.19.44.99**, office source **119.148.18.62/32**.

## One-time set-up (each engineer, own credentials)

```powershell
winget install --id Hashicorp.Terraform -e
winget install --id Amazon.AWSCLI -e
aws configure --profile nexora          # your OWN access key; region us-east-2; output json
$env:AWS_PROFILE = "nexora"
aws sts get-caller-identity
```

## Bootstrap the state bucket (once per team — done by Ramiza on 25 Nov 2026)

```powershell
cd terraform\bootstrap
terraform init
terraform apply -var "owner=<your name>" -var "bucket_suffix=4821"
```
The bootstrap's own local state stays on that engineer's machine (git-ignored) and is backed up privately.

## Plan / apply PROD (one engineer at a time — announce it in the team chat)

```powershell
cd terraform\prod
$env:AWS_PROFILE = "nexora"
terraform init "-backend-config=backend.hcl"     # quotes are required in PowerShell
terraform fmt
terraform validate
terraform plan -out tfplan
terraform apply tfplan
terraform output
```
Paste the plan summary line (`Plan: X to add, Y to change, Z to destroy`) into the Redmine ticket.
After an apply, `terraform plan` must report **No changes**.

## Container Registry & Keyless ECR Pull (D3-05 / #657262)

Private container images are stored in Amazon ECR (`072262450408.dkr.ecr.us-east-2.amazonaws.com/opsflow-vega-backend`
and `opsflow-vega-frontend`). K3s pulls images without `imagePullSecrets` using the `nexora-vega-ec2` IAM instance profile
and the kubelet `ecr-credential-provider` plugin configured on `nexora-vega-prod-node`:

- Binary: `/var/lib/rancher/credentialprovider/bin/ecr-credential-provider` (built from `k8s.io/cloud-provider-aws` `v1.31.1`)
- Provider config: `/var/lib/rancher/credentialprovider/config.yaml` (`*.dkr.ecr.*.amazonaws.com`, `defaultCacheDuration: 12h`)
- K3s kubelet flags in `/etc/rancher/k3s/config.yaml`:
  - `image-credential-provider-config=/var/lib/rancher/credentialprovider/config.yaml`
  - `image-credential-provider-bin-dir=/var/lib/rancher/credentialprovider/bin`

## Access to the node: SSH (instructor decision, ASM-14)

SSM Session Manager / Run Command are not available to engineer users in this account, so access is SSH:
key pair login only (no passwords, no root login), port 22 open to the office /32 only.

1. Each engineer creates their own key once (private key never leaves the workstation):
   ```powershell
   ssh-keygen -t ed25519 -f "$HOME\.ssh\nexora-vega-prod" -C "<name>@nexora-vega-prod"
   ```
2. Add the **public** key (`.pub` content) as a new line in `ssh_public_keys` in `terraform/prod/vega.auto.tfvars`
   (PR). Keys are installed at first boot, so a new key reaches the node at the next instance replacement / rebuild.
3. Connect from the office network:
   ```powershell
   ssh -i "$HOME\.ssh\nexora-vega-prod" ubuntu@3.19.44.99
   sudo k3s kubectl get nodes
   ```
If SSH reports `REMOTE HOST IDENTIFICATION HAS CHANGED` after a rebuild: `ssh-keygen -R 3.19.44.99`.

## Checks and evidence (repo root, office network)

```powershell
.\scripts\aws\prod-node-check.ps1 -HostIp 3.19.44.99                                   # k3s, node, pods, memory, disk -> log
.\scripts\aws\prod-reboot-test.ps1 -InstanceId i-0832faf1bebf1a3f9 -HostIp 3.19.44.99   # D3-04.2 reboot test -> log
```
Reboot test result 25 Nov 2026: status checks OK after 62 s, node Ready with K3s active after 105 s, no manual step.

## Stop / start (saves compute cost; EIP and EBS still charged)

```powershell
aws ec2 stop-instances  --instance-ids i-0832faf1bebf1a3f9
aws ec2 start-instances --instance-ids i-0832faf1bebf1a3f9
```
K3s is an enabled systemd service and starts by itself; check with `prod-node-check.ps1`.

## Clean-up (by Tue 1 Dec 12:00)

`terraform destroy` in `terraform/prod` (paste summary in Redmine), then empty and delete the state bucket
(`terraform destroy` in `terraform/bootstrap` after emptying all object versions), delete your access key, then check
Tag Editor for `Team=t06-vega`.
