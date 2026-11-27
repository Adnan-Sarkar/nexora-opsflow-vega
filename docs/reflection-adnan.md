# Engineer Reflection - Adnan Sarkar

Name: Adnan Sarkar  
Team: T06 Vega  
Project: Nexora OpsFlow v1.0  
Date: 27 November 2026

## What I Worked On

Over the last five days, my main focus was on the architecture diagrams, the Jenkins CI/CD pipeline, CloudWatch monitoring on AWS, and the Day 5 resilience and rebuild tests.

- On Day 1, I drew the first architecture diagram (`architecture-v1`), and compared Kubernetes options for `DR-1` before we picked K3s.

- On Day 2, I installed Jenkins inside the DEV Vagrant VM using code, added the read-only GitHub credential, and built the first `Jenkinsfile` to run tests and build the frontend and backend Docker images.

- On Day 3, I added commit-based image tagging, the Trivy security scan gate, `DR-2`, and automatic deployment and smoke testing on the DEV cluster.

- On Day 4, I updated the pipeline for PROD promotion using release tags (`v1.0.x`) and a manual approval step, locked down PROD K8s port `6443` with a scoped `jenkins-deployer` kubeconfig (`DR-3`), started `docs/runbook.md`, and added the CloudWatch log group and EC2 auto-recovery alarm in Terraform.

- On Day 5, I ran the EC2 reboot test (65.8 seconds recovery), did the full Terraform destroy and rebuild test with Tanvir, and finished the hardening roadmap, decision log, and architecture diagram v2.

## The Hardest Problems and How I Solved Them

I ran into a few tough issues during Days 4 and 5:

1. **ECR immutable tag and Jenkins verification errors:** When I re-ran the Jenkins pipeline on the same commit, `docker push` failed because our ECR repositories use immutable tags. Also, the last stage failed because `kubectl` `jsonpath` did not format newlines properly. I fixed Stage 7 so it checks for the immutable tag message and continues safely, and I changed Stage 10 to use `kubectl get -o custom-columns`.
2. **Sudden Trivy failure on Day 5 morning:** Builds #29 to #31 started failing because of a new `HIGH` CVE in `libxml2` inside the frontend image. Even after rebuilding, Docker kept reusing old cached layers. I deleted the old frontend images on the DEV VM with `docker rmi` so Docker had to pull fresh Alpine packages (`libxml2 2.13.9-r5`), and Build #32 passed.
3. **Timed PROD rebuild coordination:** My AWS IAM user did not have SSM permission or the SSH key for the PROD server. After I ran `terraform destroy` and `terraform apply` to recreate the EC2 instance, I worked with Tanvir so he could run `deploy-prod.sh`, restore the MySQL backup from S3, and send me the new `jenkins-deployer` kubeconfig. I then updated the credential in Jenkins and verified the live app.

## What I Learned

Working on Jenkins, Terraform, K3s, and CloudWatch together showed me how easily one change breaks another step down the line. For example, when we destroyed and recreated the PROD EC2 instance, the old `k3s-prod-kubeconfig` in Jenkins stopped working until we generated a new one from the rebuilt cluster.

I also learned not to trust cached Docker builds blindly. Even with `apk upgrade` in the Dockerfile, Docker kept reusing old layers and failing the Trivy scan until I manually removed the cached images on the DEV VM.

Finally, keeping the runbook updated with exact commands made the Day 5 rebuild much less stressful, because we knew what to run next. Still, because I did not have SSH or SSM access to the PROD server, we had to pause and hand off steps in chat. In future projects, I would make sure deployment scripts and kubeconfig updates are automated or accessible to the whole team.
