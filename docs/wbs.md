# Work Breakdown Structure (WBS) — Team T06 Vega

- **Engagement:** Nexora OpsFlow v1.0 go-live (Mon 23 – Fri 27 Nov 2026)
- **Source CSV:** `docs/wbs.csv` (`D1-03.1`)
- **Planned Effort:** Ramiza `27.75 h` · Tanvir `28.50 h` · Adnan `28.75 h` · **Total `85.00 h` (`12.14` man-days at `7 h/day`)**

| Task ID | Work Item / Epic | Task | Deliverable / Evidence | Ramiza (h) | Tanvir (h) | Adnan (h) | Total (h) | Assignee | Target |
| :--- | :--- | :--- | :--- | :---: | :---: | :---: | :---: | :--- | :--- |
| **1** | **Day 1 · Mobilise, Plan & Design** | — | — | **2.75** | **3.50** | **3.25** | **9.50** | Epic — owner: Ramiza (creates Epics) | D1 · Mon 23 Nov |
| `D1-01.1` | D1-01 Repository & access — Owner: Tanvir | Import OpsFlow, set upstream remote, add teammates + engineering lead | Repo URL + collaborator list (due 11:00) | 0.00 | 1.00 | 0.00 | 1.00 | Tanvir | D1 · Mon 23 Nov |
| `D1-01.2` | D1-01 Repository & access — Owner: Tanvir | Repository hygiene: .gitignore, .gitattributes, docs/ folder, repository rules | .gitignore, docs/repository-rules.md, merged PR | 0.00 | 0.50 | 0.00 | 0.50 | Tanvir | D1 · Mon 23 Nov |
| `D1-02.1` | D1-02 Understand the engagement — Owner: Tanvir | Split handbook, Redmine guide and repo study; run the walkthrough | Walkthrough held; each engineer explains client, product, week, assessment | 0.00 | 0.00 | 0.50 | 0.50 | Adnan | D1 · Mon 23 Nov |
| `D1-02.2` | D1-02 Understand the engagement — Owner: Tanvir | Run backend tests locally (npm test) | Backend test result | 0.00 | 0.00 | 0.50 | 0.50 | Adnan | D1 · Mon 23 Nov |
| `D1-02.3` | D1-02 Understand the engagement — Owner: Tanvir | Assumptions log in docs/ | docs/assumptions-log.md merged (due 15:00) | 0.00 | 0.00 | 0.25 | 0.25 | Adnan | D1 · Mon 23 Nov |
| `D1-02.4` | D1-02 Understand the engagement — Owner: Tanvir | Knowledge Sharing record in Redmine wiki | Wiki: Knowledge Sharing page | 0.00 | 0.00 | 0.25 | 0.25 | Adnan | D1 · Mon 23 Nov |
| `D1-03.1` | D1-03 WBS & Redmine plan — Owner: All | WBS in docs/ (xlsx + csv) | docs/wbs.xlsx + docs/wbs.csv merged (due 15:00) | 0.25 | 0.00 | 0.00 | 0.25 | All | D1 · Mon 23 Nov |
| `D1-03.2` | D1-03 WBS & Redmine plan — Owner: All | Redmine: 5 Epics + 22 Stories (version, parent, watchers, criteria) | Issues list link | 0.75 | 0.00 | 0.00 | 0.75 | All | D1 · Mon 23 Nov |
| `D1-03.3` | D1-03 WBS & Redmine plan — Owner: All | Redmine: Tasks with owner, estimate and dates | Issues list link | 1.25 | 0.00 | 0.00 | 1.25 | All | D1 · Mon 23 Nov |
| `D1-03.4` | D1-03 WBS & Redmine plan — Owner: All | Redmine: relations (precedes/blocks) and Gantt check | Gantt link (plan due 15:00) | 0.25 | 0.00 | 0.00 | 0.25 | All | D1 · Mon 23 Nov |
| `D1-03.5` | D1-03 WBS & Redmine plan — Owner: All | Redmine wiki: start page + Daily Stand-ups page | Wiki pages with Day 1 entry | 0.25 | 0.00 | 0.00 | 0.25 | All | D1 · Mon 23 Nov |
| `D1-04.1` | D1-04 Architecture design & DR-1 — Owner: Adnan | Network and security-group design (CIDR 10.16.0.0/16, ports, sources) | Table used in diagram v1 | 0.00 | 0.00 | 0.25 | 0.25 | Adnan | D1 · Mon 23 Nov |
| `D1-04.2` | D1-04 Architecture design & DR-1 — Owner: Adnan | Architecture diagram v1 in draw.io (source + PNG) | docs/architecture-v1.drawio + .png | 0.00 | 0.00 | 1.00 | 1.00 | Adnan | D1 · Mon 23 Nov |
| `D1-04.3` | D1-04 Architecture design & DR-1 — Owner: Adnan | DR-1 draft: K3s vs Kind vs Minikube | docs/dr-1-kubernetes-distribution.md | 0.00 | 0.00 | 0.50 | 0.50 | Adnan | D1 · Mon 23 Nov |
| `D1-05.1` | D1-05 DEV VM foundation — Owner: Ramiza | Vagrantfile: Ubuntu VM, 4 vCPU / 8 GB, host-only IP | dev-vm/Vagrantfile | 0.00 | 0.50 | 0.00 | 0.50 | Ramiza | D1 · Mon 23 Nov |
| `D1-05.2` | D1-05 DEV VM foundation — Owner: Ramiza | Shell provisioning: single-node K3s | dev-vm/scripts/provision-k3s.sh | 0.00 | 1.00 | 0.00 | 1.00 | Ramiza | D1 · Mon 23 Nov |
| `D1-05.3` | D1-05 DEV VM foundation — Owner: Ramiza | Rebuild test: vagrant destroy + vagrant up, node Ready | Rebuild output + kubectl get nodes | 0.00 | 0.50 | 0.00 | 0.50 | Ramiza | D1 · Mon 23 Nov |
| **** | **Day 2 · Containers, DEV Kubernetes & Jenkins** | — | — | **** | **** | **** | **** |  |  |
| `D2-01.1` | D2-01 Frontend & backend containerisation — Owner: Ramiza | Backend Dockerfile + .dockerignore (minimal base, non-root) | Dockerfile, image runs | 2.00 | 0.00 | 0.00 | 2.00 | Ramiza | D2 · Tue 24 Nov |
| `D2-01.2` | D2-01 Frontend & backend containerisation — Owner: Ramiza | Frontend Dockerfile + .dockerignore (multi-stage, non-root static server) | Dockerfile, image runs | 2.50 | 0.00 | 0.00 | 2.50 | Ramiza | D2 · Tue 24 Nov |
| `D2-01.3` | D2-01 Frontend & backend containerisation — Owner: Ramiza | Version tags; record image sizes and run-as user; images available to K3s | Image sizes + user per container | 1.00 | 0.00 | 0.00 | 1.00 | Ramiza | D2 · Tue 24 Nov |
| `D2-02.1` | D2-02 Kubernetes deployment in DEV — Owner: Tanvir | Namespace opsflow-dev, ConfigMaps and Secrets | Manifests in repo | 0.00 | 1.00 | 0.00 | 1.00 | Tanvir | D2 · Tue 24 Nov |
| `D2-02.2` | D2-02 Kubernetes deployment in DEV — Owner: Tanvir | Backend + frontend Deployments and Services; probes, requests, limits | All pods ready output | 0.00 | 2.00 | 0.00 | 2.00 | Ramiza | D2 · Tue 24 Nov |
| `D2-02.3` | D2-02 Kubernetes deployment in DEV — Owner: Tanvir | Reachable from host browser; DR-1 updated with measured resource use | Browser check + DR-1 update | 0.00 | 1.00 | 0.00 | 1.00 | Adnan | D2 · Tue 24 Nov |
| `D2-03.1` | D2-03 MySQL integration & persistence — Owner: Tanvir | MySQL StatefulSet, PVC, Secret and schema/seed initialisation | Manifests; backend connected | 0.00 | 2.00 | 0.00 | 2.00 | Tanvir | D2 · Tue 24 Nov |
| `D2-03.2` | D2-03 MySQL integration & persistence — Owner: Tanvir | Persistence test: UI order survives MySQL pod delete/recreate | Before-and-after evidence | 0.00 | 1.00 | 0.00 | 1.00 | Tanvir | D2 · Tue 24 Nov |
| `D2-04.1` | D2-04 Jenkins & first pipeline — Owner: Adnan | Jenkins in the DEV VM installed as code | Provisioning script | 0.00 | 0.00 | 2.50 | 2.50 | Adnan | D2 · Tue 24 Nov |
| `D2-04.2` | D2-04 Jenkins & first pipeline — Owner: Adnan | Read-only GitHub credential in Jenkins credential store | Credential names (never values) | 0.00 | 0.00 | 0.75 | 0.75 | Adnan | D2 · Tue 24 Nov |
| `D2-04.3` | D2-04 Jenkins & first pipeline — Owner: Adnan | Jenkinsfile: poll main, run backend tests, build both images | Jenkinsfile in repo | 0.00 | 0.00 | 2.50 | 2.50 | Adnan | D2 · Tue 24 Nov |
| `D2-04.4` | D2-04 Jenkins & first pipeline — Owner: Adnan | First successful pipeline run triggered by a merge to main | Link to first successful run | 0.00 | 0.00 | 0.75 | 0.75 | Adnan | D2 · Tue 24 Nov |
| **3** | **Day 3 · Secure Pipeline & AWS Platform** | — | — | **7.00** | **7.00** | **5.50** | **19.50** | Epic — owner: Ramiza (creates Epics) | D3 · Wed 25 Nov |
| `D3-01.1` | D2-04 Jenkins & first pipeline — Owner: Adnan | Tag images with short commit ID and traceable version | Image tags traceable to commit | 0.00 | 1.00 | 0.00 | 1.00 | Tanvir | D3 · Wed 25 Nov |
| `D3-01.2` | D2-04 Jenkins & first pipeline — Owner: Adnan | Trivy scan stage with severity gate; archive reports | Trivy reports in Jenkins | 0.00 | 2.00 | 0.00 | 2.00 | Tanvir | D3 · Wed 25 Nov |
| `D3-01.3` | D2-04 Jenkins & first pipeline — Owner: Adnan | DR-2 and Trivy triage table v1 | docs/dr-2-*.md, docs/trivy-triage.md | 0.00 | 1.50 | 0.00 | 1.50 | Tanvir | D3 · Wed 25 Nov |
| `D3-02.1` | D3-02 Automated DEV deployment & verification — Owner: | Deploy stage: exact built image to DEV + rollout status | Pipeline stage | 0.00 | 0.00 | 2.00 | 2.00 | Adnan | D3 · Wed 25 Nov |
| `D3-02.2` | D3-02 Automated DEV deployment & verification — Owner: | Verification: readiness, health endpoint, functional smoke test | Successful end-to-end run | 0.00 | 0.00 | 2.50 | 2.50 | Adnan | D3 · Wed 25 Nov |
| `D3-02.3` | D3-02 Automated DEV deployment & verification — Owner: | Deliberately failed run showing the pipeline stops | Link to failed run | 0.00 | 0.00 | 1.00 | 1.00 | Adnan | D3 · Wed 25 Nov |
| `D3-03.1` | D3-03 Terraform: network, security & IAM — Owner: ramiza | Terraform skeleton: provider, variables, outputs, tags, state outside Git | Terraform code | 1.00 | 0.00 | 0.00 | 1.00 | Ramiza | D3 · Wed 25 Nov |
| `D3-03.2` | D3-03 Terraform: network, security & IAM — Owner: ramiza | VPC 10.16.0.0/16, public subnet, internet gateway, route table | Plan/apply output | 1.25 | 0.00 | 0.00 | 1.25 | Ramiza | D3 · Wed 25 Nov |
| `D3-03.3` | D3-03 Terraform: network, security & IAM — Owner: ramiza | Security groups per §5.3 + least-privilege IAM role and instance profile | SG rules + tags | 1.75 | 0.00 | 0.00 | 1.75 | Ramiza | D3 · Wed 25 Nov |
| `D3-04.1` | D3-04 EC2 & Kubernetes on PROD — Owner: ramiza | EC2 + EBS via Terraform; automated K3s install | Running PROD cluster | 2.00 | 0.00 | 0.00 | 2.00 | Ramiza | D3 · Wed 25 Nov |
| `D3-04.2` | D3-04 EC2 & Kubernetes on PROD — Owner: ramiza | Reboot test: cluster returns with no manual steps | Reboot test evidence | 0.50 | 0.00 | 0.00 | 0.50 | Ramiza | D3 · Wed 25 Nov |
| `D3-04.3` | D3-04 EC2 & Kubernetes on PROD — Owner: ramiza | DR-1 final + cost record started | DR-1 final, docs/cost-record.md | 0.50 | 0.00 | 0.00 | 0.50 | Ramiza | D3 · Wed 25 Nov |
| `D3-05.1` | D3-05 Amazon ECR integration — Owner: tanvir | ECR repositories opsflow-vega-frontend/-backend + lifecycle policy | ECR image list | 0.00 | 1.00 | 0.00 | 1.00 | Tanvir | D3 · Wed 25 Nov |
| `D3-05.2` | D3-05 Amazon ECR integration — Owner: tanvir | Pipeline publishes images; PROD pulls without long-lived keys | Pull from ECR works | 0.00 | 1.50 | 0.00 | 1.50 | Tanvir | D3 · Wed 25 Nov |
| **4** | **c** | — | — | **6.50** | **6.50** | **7.00** | **20.00** | Epic — owner: Ramiza (creates Epics) | D4 · Thu 26 Nov |
| `D4-01.1` | D4-01 PROD application & MySQL — Owner: Tanvir | Namespace opsflow-prod; PROD ConfigMaps and Secrets (own values) | Manifests | 0.00 | 0.00 | 1.00 | 1.00 | Adnan | D4 · Thu 26 Nov |
| `D4-01.2` | D4-01 PROD application & MySQL — Owner: Tanvir | MySQL on EBS-backed storage; order survives MySQL pod restart | Persistence evidence | 0.00 | 0.00 | 1.50 | 1.50 | Adnan | D4 · Thu 26 Nov |
| `D4-01.3` | D4-01 PROD application & MySQL — Owner: Tanvir | Frontend/backend 2+ replicas, probes, limits; approved ranges only | Replica + exposure evidence | 0.00 | 0.00 | 1.00 | 1.00 | Adnan | D4 · Thu 26 Nov |
| `D4-02.1` | D4-02 Pipeline promotion to PROD — Owner: Adnan | Release-tag (v1.0.x) trigger + manual approval stage | Jenkinsfile | 0.00 | 1.50 | 0.00 | 1.50 | Tanvir | D4 · Thu 26 Nov |
| `D4-02.2` | D4-02 Pipeline promotion to PROD — Owner: Adnan | Secure Jenkins access to PROD + DR-3 | docs/dr-3-prod-access.md | 0.00 | 1.50 | 0.00 | 1.50 | Tanvir | D4 · Thu 26 Nov |
| `D4-02.3` | D4-02 Pipeline promotion to PROD — Owner: Adnan | Promote same digest to PROD + verification; v1.0.0 release record | Run link, DEV/PROD digest comparison | 0.00 | 2.00 | 0.00 | 2.00 | Tanvir | D4 · Thu 26 Nov |
| `D4-02.4` | D4-02 Pipeline promotion to PROD — Owner: Adnan | Runbook started: start, stop and release procedures | docs/runbook.md | 0.00 | 1.50 | 0.00 | 1.50 | Tanvir | D4 · Thu 26 Nov |
| `D4-03.1` | D4-03 CloudWatch metrics, logs & alarm — Owner: Adnan | Instance CPU + status checks; one app log source with short retention | Log extract with DB connection messages | 0.00 | 0.00 | 2.00 | 2.00 | Adnan | D4 · Thu 26 Nov |
| `D4-03.2` | D4-03 CloudWatch metrics, logs & alarm — Owner: Adnan | Alarm with automatic EC2 recovery (+ any justified alarm) | Alarm configuration | 0.00 | 0.00 | 1.50 | 1.50 | Adnan | D4 · Thu 26 Nov |
| `D4-04.1` | D4-04 Team monitoring platform — Owner: Ramiza | Prometheus + Grafana deployed as code outside PROD | Monitoring code in repo | 2.50 | 0.00 | 0.00 | 2.50 | Ramiza | D4 · Thu 26 Nov |
| `D4-04.2` | D4-04 Team monitoring platform — Owner: Ramiza | Scrape DEV and PROD securely; team/env labels; all targets up | Prometheus targets page | 2.50 | 0.00 | 0.00 | 2.50 | Ramiza | D4 · Thu 26 Nov |
| `D4-04.3` | D4-04 Team monitoring platform — Owner: Ramiza | DR-4 monitoring connectivity | docs/dr-4-*.md | 1.50 | 0.00 | 0.00 | 1.50 | Ramiza | D4 · Thu 26 Nov |
| **5** | **Day 5 · Reliability, Resilience & Release Freeze** | — | — | **6.00** | **4.50** | **6.50** | **17.00** | Epic — owner: Ramiza (creates Epics) | D5 · Fri 27 Nov |
| `D5-01.1` | D5-01 Grafana dashboards & alert — Owner: Ramiza | Dashboard 'Nexora OpsFlow — Team Vega' comparing DEV and PROD | Grafana dashboard | 1.50 | 0.00 | 0.00 | 1.50 | Ramiza | D5 · Fri 27 Nov |
| `D5-01.2` | D5-01 Grafana dashboards & alert — Owner: Ramiza | Availability alert tested firing and resolving | Timestamps fired/resolved | 1.00 | 0.00 | 0.00 | 1.00 | Ramiza | D5 · Fri 27 Nov |
| `D5-02.1` | D5-02 Rolling update, scaling & rollback — Owner: Ramiza | Zero-downtime release; scale out and in | Release evidence | 1.25 | 0.00 | 0.00 | 1.25 | Ramiza | D5 · Fri 27 Nov |
| `D5-02.2` | D5-02 Rolling update, scaling & rollback — Owner: Ramiza | Bad release rolled back; rollback record with timings | docs/rollback-record.md | 1.75 | 0.00 | 0.00 | 1.75 | Ramiza | D5 · Fri 27 Nov |
| `D5-03.1` | D5-03 MySQL backup & restore — Owner: Tanvir | Backup stored off the instance + DR-5 | docs/dr-5-*.md | 0.00 | 2.00 | 0.00 | 2.00 | Tanvir | D5 · Fri 27 Nov |
| `D5-03.2` | D5-03 MySQL backup & restore — Owner: Tanvir | Restore into a controlled target; verify records; state RPO | docs/backup-restore-record.md | 0.00 | 2.00 | 0.00 | 2.00 | Tanvir | D5 · Fri 27 Nov |
| `D5-04.1` | D5-04 Resilience tests, documentation & freeze — Owner: Adnan | Pod-kill, database-restart and instance-reboot tests with measured RTO | Resilience test log | 0.00 | 0.00 | 1.50 | 1.50 | Adnan | D5 · Fri 27 Nov |
| `D5-04.2` | D5-04 Resilience tests, documentation & freeze — Owner: Adnan | Timed rebuild from Terraform + runbook | Timed rebuild record | 0.00 | 0.00 | 1.50 | 1.50 | Adnan | D5 · Fri 27 Nov |
| `D5-04.3` | D5-04 Resilience tests, documentation & freeze — Owner: Adnan | Runbook final, Hardening Roadmap, diagram v2, decision log | docs/ files | 0.00 | 0.00 | 2.00 | 2.00 | Adnan | D5 · Fri 27 Nov |
| `D5-04.4` | D5-04 Resilience tests, documentation & freeze — Owner: Adnan | RELEASE.md, release-declaration ticket, tag v1.0-prr | Tag + commit ID (by 16:30) | 0.00 | 0.00 | 1.00 | 1.00 | Adnan | D5 · Fri 27 Nov |
| `D5-04.5` | D5-04 Resilience tests, documentation & freeze — Owner: Adnan | Engineer reflection — Ramiza (written by Ramiza) | docs/reflection-ramiza.md | 0.50 | 0.00 | 0.00 | 0.50 | Ramiza | D5 · Fri 27 Nov |
| `D5-04.6` | D5-04 Resilience tests, documentation & freeze — Owner: Adnan | Engineer reflection — Tanvir (written by Tanvir) | docs/reflection-tanvir.md | 0.00 | 0.50 | 0.00 | 0.50 | Tanvir | D5 · Fri 27 Nov |
