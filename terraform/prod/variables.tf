# Inputs for PROD. Values for this team are in vega.auto.tfvars. Redmine D3-03.1
variable "region" {
  description = "Team region (T04-T06: us-east-2)"
  type        = string
  default     = "us-east-2"
  validation {
    condition     = var.region == "us-east-2"
    error_message = "Team Vega works only in us-east-2 (AWS Usage Guidelines 3.1)."
  }
}

variable "aws_profile" {
  description = "Local AWS CLI profile holding YOUR OWN access key (never committed)"
  type        = string
  default     = "nexora"
}

variable "owner" {
  description = "Engineer responsible for the resources (Owner tag)"
  type        = string
}

variable "availability_zone" {
  description = "Single AZ for the single-node PROD (chosen explicitly, Guidelines 3.2)"
  type        = string
  default     = "us-east-2a"
}

variable "vpc_cidr" {
  description = "Team VPC CIDR block (Guidelines 3.3)"
  type        = string
  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0)) && endswith(var.vpc_cidr, "/16")
    error_message = "Use the team /16 block."
  }
}

variable "approved_source_cidrs" {
  description = "Approved sources: the office public IP as a single /32 (Guidelines 3.4)"
  type        = list(string)
  validation {
    condition     = length(var.approved_source_cidrs) > 0 && alltrue([for c in var.approved_source_cidrs : endswith(c, "/32") && c != "0.0.0.0/32"])
    error_message = "Approved sources must be single /32 addresses - never 0.0.0.0/0."
  }
}

variable "http_ports" {
  description = "OpsFlow entry point port(s) on the instance, open to approved sources only"
  type        = list(number)
  default     = [80]
}

variable "kube_api_source_cidrs" {
  description = "Sources allowed to reach the Kubernetes API (6443). Empty until DR-3 decides the PROD access method"
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for c in var.kube_api_source_cidrs : c != "0.0.0.0/0"])
    error_message = "The Kubernetes API is never open to 0.0.0.0/0."
  }
}

variable "metrics_port" {
  description = "Port Prometheus scrapes on PROD (decided in DR-4); null = no rule yet"
  type        = number
  default     = null
}

variable "monitoring_source_cidrs" {
  description = "Monitoring platform source (office /32) allowed on metrics_port"
  type        = list(string)
  default     = []
}

variable "permissions_boundary_name" {
  description = "Boundary required on every IAM role/user the team creates (Guidelines 5.3)"
  type        = string
  default     = "BJIT-ACADEMY-YSD6-DEVOPS-CLOUD-TEAM-BOUNDARY"
}

variable "instance_type" {
  description = "PROD instance size (t3/t3a/t4g micro-large). t3a.medium = 2 vCPU / 4 GiB, amd64 like DEV"
  type        = string
  default     = "t3a.medium"
  validation {
    condition     = can(regex("^t(3|3a)\\.(micro|small|medium|large)$", var.instance_type))
    error_message = "Use t3 or t3a micro-large (amd64 images; t4g would need arm64 builds)."
  }
}

variable "root_volume_gb" {
  description = "Root gp3 volume size in GiB (max 50)"
  type        = number
  default     = 30
  validation {
    condition     = var.root_volume_gb >= 20 && var.root_volume_gb <= 50
    error_message = "Root volume must be 20-50 GiB."
  }
}

variable "k3s_version" {
  description = "K3s release - same as DEV so DEV is a faithful rehearsal of PROD (DR-1)"
  type        = string
  default     = "v1.37.2+k3s1"
}

variable "ssh_public_keys" {
  description = "PUBLIC SSH keys allowed to log in as 'ubuntu' (first one becomes the EC2 key pair). Never private keys."
  type        = list(string)
  validation {
    condition     = length(var.ssh_public_keys) > 0 && alltrue([for k in var.ssh_public_keys : can(regex("^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp256) [A-Za-z0-9+/=]+( .*)?$", k))])
    error_message = "Provide at least one OpenSSH PUBLIC key (ssh-ed25519 AAAA... comment)."
  }
}

variable "enable_ssh" {
  description = "Open TCP 22 to the approved sources (office /32) - PROD access method chosen by the instructor"
  type        = bool
  default     = true
}
