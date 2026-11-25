# PROD Terraform configuration - Nexora OpsFlow, Team T06 Vega. Redmine D3-03.1
terraform {
  required_version = ">= 1.10.0" # needed for S3-native state locking (use_lockfile)

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Remote state in the bootstrap bucket (AWS Usage Guidelines 6.1). Bucket name and profile come from
  # backend.hcl:   terraform init -backend-config=backend.hcl
  backend "s3" {
    key          = "prod/terraform.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}
