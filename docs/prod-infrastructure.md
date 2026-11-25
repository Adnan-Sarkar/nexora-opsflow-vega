# PROD infrastructure on AWS — Team T06 Vega (runbook part 1)

Region **us-east-2 (Ohio)** · single AZ **us-east-2a** · everything built with Terraform (`terraform/`).
Redmine D3-03 (#657253) and D3-04 (#657257).

## What Terraform builds

| Layer | Resources (Name tag) | File | Ticket |
|---|---|---|---|
| State | S3 bucket `nexora-vega-tfstate-<suffix>` (versioned, encrypted, private) | `terraform/bootstrap/` | D3-03.1 |
| Network | VPC `nexora-vega-prod-vpc` (team /16), public subnet `…-public-subnet` (/24, us-east-2a), IGW, route table; default SG locked | `network.tf` | D3-03.2 |
| Security | SG `nexora-vega-prod-sg`: HTTP from office /32 only; no SSH (SSM instead); 6443 and metrics closed until DR-3 / DR-4; egress all | `security.tf` | D3-03.3 |
| Identity | Role + instance profile `nexora-vega-ec2` (permissions boundary, `TeamName=vega`): ECR pull on `opsflow-vega-*`, logs to `/nexora/vega/*`, `CWAgent` metrics, SSM core | `iam.tf` | D3-03.3 |
| Compute | EC2 `nexora-vega-prod-node` (t3a.medium, standard credits, IMDSv2), 30 GiB gp3 encrypted root (delete on termination), Elastic IP; K3s installed by user data | `ec2.tf` | D3-04.1 |

Tags on everything (provider `default_tags`): `Team=t06-vega`, `Project=nexora-opsflow`, `Environment=prod`,
`Owner`, `ManagedBy=terraform`; IAM also `TeamName=vega`.

## One-time set-up (each engineer, own credentials)

```powershell
winget install --id Hashicorp.Terraform -e
winget install --id Amazon.AWSCLI -e
aws configure --profile nexora          # your OWN access key; region us-east-2; output json
$env:AWS_PROFILE = "nexora"
aws sts get-caller-identity
```

## Bootstrap the state bucket (once per team — already done by: ______ on ______)

```powershell
cd terraform\bootstrap
terraform init
terraform apply -var "owner=<your name>" -var "bucket_suffix=<4 digits>"
```
Put the printed `state_bucket` into `terraform/prod/backend.hcl`. The bootstrap's own local state stays on that
engineer's machine (git-ignored) and is backed up privately.

## Plan / apply PROD (one engineer at a time — announce it in the team chat)

```powershell
cd terraform\prod
terraform init -backend-config=backend.hcl
terraform fmt -check
terraform validate
terraform plan -out tfplan
terraform apply tfplan
terraform output
```
Paste the plan summary line (`Plan: X to add, Y to change, Z to destroy`) into the Redmine ticket.

## Access to the node (no SSH)

```powershell
.\scripts\aws\prod-node-check.ps1 -InstanceId <id>        # read-only checks via SSM Run Command, saves a log
aws ssm start-session --target <id> --profile nexora       # interactive shell (needs the Session Manager plugin)
```

## Reboot test (D3-04.2)

```powershell
.\scripts\aws\prod-reboot-test.ps1 -InstanceId <id>
```
Pass = node `Ready` after the reboot with no manual step (K3s runs as an enabled systemd service).

## Stop / start (saves compute cost; EIP and EBS still charged)

```powershell
aws ec2 stop-instances  --instance-ids <id>
aws ec2 start-instances --instance-ids <id>
```

## Clean-up (by Tue 1 Dec 12:00)

`terraform destroy` in `terraform/prod` (paste summary in Redmine), then empty and delete the state bucket
(`terraform destroy` in `terraform/bootstrap` after emptying all object versions), then check Tag Editor for `Team=t06-vega`.
