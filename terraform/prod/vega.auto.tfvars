# Team T06 Vega - PROD values (no secrets; credentials come from your local AWS profile).
owner = "Ramiza Rahman Parsha"

# Team VPC CIDR as issued by the instructor with the AWS access (assumptions log ASM-12).
# Public subnet = 10.16.1.0/24 (cidrsubnet in network.tf).
vpc_cidr = "10.16.0.0/16"

availability_zone = "us-east-2a"

# Office public IP from an office machine:  curl -s https://checkip.amazonaws.com   (add /32)
approved_source_cidrs = ["119.148.18.62/32"] # office IP measured 25 Nov 2026

instance_type  = "t3a.medium"
root_volume_gb = 30
k3s_version    = "v1.37.2+k3s1"

# PROD access: SSH with keys, port 22 from approved_source_cidrs only (instructor decision 25 Nov, ASM-14).
# PUBLIC keys only - one line per engineer.
ssh_public_keys = [
  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILUOVD1ysCT9/nbZs7+CL1IRsj6TOZy8HY2NgRFriAke ramiza@nexora-vega-prod",
  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPYXIrXfdE3jAQPD0zqo4M+3+cXrnK47w4bw9eyrlbEd tanvir@nexora-vega-prod",
]
enable_ssh = true

# DR-3: Restrict Kubernetes API (6443) to approved office /32 IP only (never 0.0.0.0/0).
kube_api_source_cidrs = ["119.148.18.62/32"]

# DR-4: Metrics port for the team monitoring platform (DEV VM Prometheus pulls from the office /32 only).
metrics_port            = 30909
monitoring_source_cidrs = ["119.148.18.62/32"]
