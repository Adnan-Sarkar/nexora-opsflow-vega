# Engineer reflection — Ramiza Rahman Parsha (Team T06 Vega)

**Date:** 27 Nov 2026 · **Redmine:** D5-04.5 (#658223)

## What I owned

I built the DEV VM with Vagrant and K3s (D1-05), the PROD network, security groups and IAM with Terraform (D3-03),
and the PROD EC2 node with K3s and a reboot test (D3-04). On Day 4 I built the team monitoring platform outside PROD
(D4-04, DR-4). On Day 5 I delivered the DEV-vs-PROD dashboard with an availability alert (D5-01) and the release,
scaling and rollback drills on PROD (D5-02).

## The hardest problem and how I diagnosed it

During the D5-02 release, Kubernetes reported "successfully rolled out" in 13 seconds, so it looked fine. But my
probe, which called OpsFlow every 250 ms through the real user path, recorded two failures: one timeout and one 502.
I compared the failure times with the rollout output and saw that both happened exactly when an old pod was being
stopped. The new pods were already Ready, so the problem was the old pods: they closed on SIGTERM while Kubernetes
was still sending them traffic. I added a preStop pause (10 s backend, 5 s frontend) and repeated the release,
scaling and bad-release tests. The result was 0 failed requests out of 4,225. I learned that "rollout successful"
does not mean "users saw no errors".

## A decision I would defend

I placed Prometheus and Grafana in the DEV VM, not inside PROD (DR-4). If PROD fails, monitoring that runs inside
it fails too, and we would see nothing. The trade-off is one extra port on PROD (30909, office IP only, with TLS
and a password) and a monitoring setup that depends on the PROD IP address.

## What went wrong / what I would do differently

On Day 4 my Terraform plan would have deleted Adnan's new security group rule, because my branch did not have his
latest change yet. I noticed "1 to destroy" in the plan and stopped. Now I always pull `main` and read the plan
line by line before every apply. I would also avoid hard-coding the Elastic IP in configuration files.

## What I learned

- Writing infrastructure as code with Terraform, and working safely with shared state and locking.
- Building monitoring with Prometheus and Grafana, and testing that an alert really fires and resolves.
- Releasing without downtime and rolling back safely, with evidence for every claim.

## Working with the team

We shared one PROD environment, so we announced time slots in the team chat before any change. The Terraform state
lock and pull-request reviews protected us when our work overlapped.
