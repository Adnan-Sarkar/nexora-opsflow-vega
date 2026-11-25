# ==============================================================================
# D3-05: Amazon ECR Repositories, Lifecycle Policy & Jenkins CI User
# ==============================================================================

resource "aws_ecr_repository" "opsflow" {
  for_each = toset(["frontend", "backend"])

  name                 = "opsflow-${local.team}-${each.key}"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = false
  }

  tags = {
    Name = "opsflow-${local.team}-${each.key}"
  }
}

resource "aws_ecr_lifecycle_policy" "opsflow_cleanup" {
  for_each   = aws_ecr_repository.opsflow
  repository = each.value.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images older than 1 day"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 1
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 2
        description  = "Keep only the last 10 tagged images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 10
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

resource "aws_iam_user" "jenkins_ci" {
  name                 = "${local.iam_prefix}-ci"
  permissions_boundary = local.boundary

  tags = {
    Name     = "${local.iam_prefix}-ci"
    TeamName = local.team
  }
}

resource "aws_iam_access_key" "jenkins_ci" {
  user = aws_iam_user.jenkins_ci.name
}

resource "aws_iam_user_policy" "jenkins_ecr_push" {
  name = "${local.iam_prefix}-ci-ecr-push"
  user = aws_iam_user.jenkins_ci.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ECRAuthToken"
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Sid    = "ECRPushVegaRepos"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:CompleteLayerUpload",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer"
        ]
        Resource = [
          aws_ecr_repository.opsflow["frontend"].arn,
          aws_ecr_repository.opsflow["backend"].arn
        ]
      }
    ]
  })
}

output "ecr_frontend_url" {
  description = "ECR repository URL for OpsFlow frontend"
  value       = aws_ecr_repository.opsflow["frontend"].repository_url
}

output "ecr_backend_url" {
  description = "ECR repository URL for OpsFlow backend"
  value       = aws_ecr_repository.opsflow["backend"].repository_url
}

output "jenkins_ci_access_key_id" {
  description = "Access Key ID for nexora-vega-ci"
  value       = aws_iam_access_key.jenkins_ci.id
}

output "jenkins_ci_secret_access_key" {
  description = "Secret Access Key for nexora-vega-ci"
  value       = aws_iam_access_key.jenkins_ci.secret
  sensitive   = true
}
