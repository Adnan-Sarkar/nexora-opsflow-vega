# One-time bootstrap: the S3 bucket that holds the PROD Terraform state (AWS Usage Guidelines 6.1).
# Applied once by one engineer with LOCAL state (terraform.tfstate here is git-ignored and backed up
# privately). Documented in docs/prod-infrastructure.md. Redmine D3-03.1
terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "aws_profile" {
  type    = string
  default = "nexora"
}

variable "owner" {
  description = "Engineer responsible for the bucket (Owner tag)"
  type        = string
}

variable "bucket_suffix" {
  description = "Short suffix to make the global bucket name unique, e.g. 4 digits"
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9]{3,8}$", var.bucket_suffix))
    error_message = "Use 3-8 lower-case letters or digits."
  }
}

provider "aws" {
  region  = "us-east-2"
  profile = var.aws_profile
  default_tags {
    tags = {
      Team        = "t06-vega"
      Project     = "nexora-opsflow"
      Environment = "prod"
      Owner       = var.owner
      ManagedBy   = "terraform"
    }
  }
}

resource "aws_s3_bucket" "tfstate" {
  bucket = "nexora-vega-tfstate-${var.bucket_suffix}"
  tags   = { Name = "nexora-vega-tfstate-${var.bucket_suffix}" }
}

resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
  }
}

resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket                  = aws_s3_bucket.tfstate.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "state_bucket" {
  value = aws_s3_bucket.tfstate.bucket
}
