# Least-privilege identity for the PROD instance (Guidelines 2.4, 5.3). No access keys on the server.
# Redmine D3-03.3
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ec2" {
  name                 = "${local.iam_prefix}-ec2"
  description          = "PROD node: pull own ECR images, write own logs/metrics"
  assume_role_policy   = data.aws_iam_policy_document.ec2_assume.json
  permissions_boundary = local.boundary
  tags                 = { TeamName = local.team }
}

data "aws_iam_policy_document" "ec2_least_privilege" {
  # ECR login token is account-wide by design (cannot be scoped to a repository).
  statement {
    sid       = "EcrAuthToken"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }
  # Pull only from the team's repositories (created in D3-05).
  statement {
    sid = "EcrPullTeamRepos"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
    ]
    resources = ["arn:aws:ecr:${var.region}:${local.account_id}:repository/opsflow-${local.team}-*"]
  }
  # Ship one application log source to the team's log groups (D4).
  statement {
    sid = "CloudWatchLogsTeamGroups"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams",
    ]
    resources = [
      "arn:aws:logs:${var.region}:${local.account_id}:log-group:/nexora/${local.team}/*",
      "arn:aws:logs:${var.region}:${local.account_id}:log-group:/nexora/${local.team}/*:log-stream:*",
    ]
  }
  # CloudWatch agent metrics, only in its own namespace.
  statement {
    sid       = "CloudWatchAgentMetrics"
    actions   = ["cloudwatch:PutMetricData"]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "cloudwatch:namespace"
      values   = ["CWAgent"]
    }
  }
  # Off-instance MySQL backup & restore to team S3 bucket (D5-03).
  statement {
    sid = "S3TeamBackups"
    actions = [
      "s3:PutObject",
      "s3:GetObject",
      "s3:ListBucket",
    ]
    resources = [
      aws_s3_bucket.backups.arn,
      "${aws_s3_bucket.backups.arn}/*",
    ]
  }
}

resource "aws_iam_role_policy" "ec2_least_privilege" {
  name   = "${local.iam_prefix}-ec2-least-privilege"
  role   = aws_iam_role.ec2.id
  policy = data.aws_iam_policy_document.ec2_least_privilege.json
}


resource "aws_iam_instance_profile" "ec2" {
  name = "${local.iam_prefix}-ec2"
  role = aws_iam_role.ec2.name
  tags = { TeamName = local.team }
}
