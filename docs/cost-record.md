# Cost record — Team T06 Vega (AWS Usage Guidelines 7.4, Appendix B)

Budget: **$10 for the whole engagement** (Tue 24 Nov 14:00 → Tue 1 Dec 12:00). Region us-east-2.
Prices: on-demand Linux, us-east-2, from the AWS Usage Guidelines 7.2 (check the AWS pricing page and update if different).

## Running resources

| Resource | Type / size | Price | Since | Notes |
|---|---|---|---|---|
| EC2 instance `nexora-vega-prod-node` (`i-0832faf1bebf1a3f9`) | t3a.medium (2 vCPU, 4 GiB), standard credits | $0.0376 / h (≈ $0.90 / day) | Wed 25 Nov 10:58 | Replaced at 10:58 to add the SSH key pair; first instance `i-0da6bfe158dabedb6` ran 10:28–10:58 (terminated). Stop for the weekend after the freeze |
| EBS root volume | gp3 30 GiB, encrypted | $0.08 / GB-month (≈ $0.08 / day) | Wed 25 Nov 10:58 | Charged while it exists, even when stopped. First volume deleted with the first instance |
| Elastic IP `nexora-vega-prod-eip` (3.19.44.99) | 1 public IPv4 | $0.005 / h (≈ $0.12 / day) | Wed 25 Nov 10:28 | Charged while it exists |
| S3 state bucket | `nexora-vega-tfstate-4821` | < $0.01 | Wed 25 Nov 09:55 | A few KB |
| ECR repositories | 2 × opsflow-vega-* (D3-05) | $0.10 / GB-month | — | Lifecycle policy keeps recent images |
| CloudWatch | 1 log group (1–3 d retention), alarms | cents | — | D4 |

**Run-rate while the instance runs:** ≈ $1.10 / day (EC2 0.90 + EBS 0.08 + EIP 0.12).

## Daily log

| Date | Spend to date | Forecast to 1 Dec | Changes and actions | By |
|---|---|---|---|---|
| Wed 25 Nov | ≈ $0.10 at 12:30 (estimate: running hours × price; billing data lags up to 24 h). ≈ $0.65 projected by 24:00 | ≈ $6.6 non-stop / ≈ $4.3 if stopped Fri 17:30 → Mon 07:30 | Created via Terraform: state bucket, VPC/subnet/IGW/route table, SG (HTTP + SSH from office /32), IAM role/profile, EC2 t3a.medium + 30 GiB gp3 + EIP. Instance replaced once (SSH key pair). Reboot test passed | Ramiza |
| Thu 26 Nov | ≈ $0.55 at 09:30 (estimate: running hours × price; billing data lags up to 24 h); ≈ $0.94 at 17:50 stop | ≈ $4.10 (with overnight & weekend stops) / ≈ $6.30 (non-stop) | Started `nexora-vega-prod-node` (`i-0832faf1bebf1a3f9`) at 08:35; deployed `opsflow-prod` (`D4-01`: MySQL EBS PVC + 2-replica frontend/backend, PR #25), CloudWatch (`D4-03`), & monitoring (`D4-04`); stopped EC2 at 17:50 overnight | Tanvir Hasanat |
| Fri 27 Nov | ≈ $1.01 at 08:31 → ≈ $1.41 at 16:30 freeze (includes timed rebuild replacement `i-0884607df9861ef37` + EBS/EIP; billing data lags up to 24 h) | ≈ $4.15 (with weekend stop after 16:30 freeze) / ≈ $6.35 (non-stop) | Started `i-0832faf1bebf1a3f9` at 08:31; executed Day-5 timed rebuild (`D5-04.2`): destroyed `i-0832faf1bebf1a3f9`, provisioned `i-0884607df9861ef37` on EIP `3.19.44.99`, deployed `:5c1fa3b`, restored S3 dump `opsflow-prod-20261127T060000Z.sql.gz`, and reconnected monitoring before 16:30 freeze | Tanvir Hasanat |
| Mon 30 Nov | | | | |
| Tue 1 Dec (final) | | | | |

Estimate working for Wed (to 12:30): EC2 ≈ 2.0 h × $0.0376 = $0.075; EIP ≈ 2.0 h × $0.005 = $0.010;
EBS ≈ 30 GB × $0.08 / 730 h × 2 h = $0.007; S3 ≈ $0 → **≈ $0.09**.

Forecast working (Wed 10:28 → Tue 12:00 ≈ 146 h): 146 h × $0.0376 = $5.49 EC2 + 146 h × $0.005 = $0.73 EIP + ≈ $0.50 EBS
≈ **$6.7**; stopping the instance for the weekend (≈ 62 h) saves ≈ $2.3 → ≈ **$4.4**. Leaves room for ECR, CloudWatch and
a brief second instance during the Day-5 timed rebuild.
