# Every resource gets the required tags automatically (AWS Usage Guidelines 5.2 / 6.2). Redmine D3-03.1
provider "aws" {
  region  = var.region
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

data "aws_caller_identity" "current" {}

locals {
  team        = "vega"
  name_prefix = "nexora-vega-prod" # Name tags: nexora-<team>-prod-<resource>
  iam_prefix  = "nexora-vega"      # IAM: nexora-<team>-<purpose>
  account_id  = data.aws_caller_identity.current.account_id
  boundary    = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/${var.permissions_boundary_name}"
}
