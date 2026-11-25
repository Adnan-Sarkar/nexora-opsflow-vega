# Security group for the PROD instance - Handbook 5.3 / Guidelines 3.4. Redmine D3-03.3
#   HTTP entry point  -> approved sources (office /32) only
#   SSH (22)          -> approved sources (office /32) only, key-based login (instructor decision, ASM-14)
#   Kubernetes API    -> no rule until DR-3 (kube_api_source_cidrs), never 0.0.0.0/0
#   Metrics           -> no rule until DR-4 (metrics_port + monitoring_source_cidrs)
#   MySQL             -> no rule: cluster-internal only
resource "aws_security_group" "prod" {
  name        = "${local.name_prefix}-sg"
  description = "Nexora OpsFlow PROD node - approved sources only"
  vpc_id      = aws_vpc.prod.id
  tags        = { Name = "${local.name_prefix}-sg" }
}

locals {
  http_rules    = { for pair in setproduct(var.http_ports, var.approved_source_cidrs) : "${pair[0]}-${pair[1]}" => { port = pair[0], cidr = pair[1] } }
  metrics_rules = var.metrics_port == null ? {} : { for c in var.monitoring_source_cidrs : c => c }
  ssh_rules     = var.enable_ssh ? toset(var.approved_source_cidrs) : toset([])
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  for_each          = local.ssh_rules
  security_group_id = aws_security_group.prod.id
  description       = "SSH (key only) from approved source"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = each.value
  tags              = { Name = "${local.name_prefix}-sg-ssh" }
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  for_each          = local.http_rules
  security_group_id = aws_security_group.prod.id
  description       = "OpsFlow entry point from approved source"
  ip_protocol       = "tcp"
  from_port         = each.value.port
  to_port           = each.value.port
  cidr_ipv4         = each.value.cidr
  tags              = { Name = "${local.name_prefix}-sg-http" }
}

resource "aws_vpc_security_group_ingress_rule" "kube_api" {
  for_each          = toset(var.kube_api_source_cidrs)
  security_group_id = aws_security_group.prod.id
  description       = "Kubernetes API (DR-3 access method)"
  ip_protocol       = "tcp"
  from_port         = 6443
  to_port           = 6443
  cidr_ipv4         = each.value
  tags              = { Name = "${local.name_prefix}-sg-kubeapi" }
}

resource "aws_vpc_security_group_ingress_rule" "metrics" {
  for_each          = local.metrics_rules
  security_group_id = aws_security_group.prod.id
  description       = "Metrics scrape from the team monitoring platform (DR-4)"
  ip_protocol       = "tcp"
  from_port         = var.metrics_port
  to_port           = var.metrics_port
  cidr_ipv4         = each.value
  tags              = { Name = "${local.name_prefix}-sg-metrics" }
}

# Outbound: packages, K3s download, ECR and CloudWatch endpoints (no NAT/VPC endpoints available).
resource "aws_vpc_security_group_egress_rule" "all_out" {
  security_group_id = aws_security_group.prod.id
  description       = "Outbound to AWS APIs, ECR and package mirrors"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
  tags              = { Name = "${local.name_prefix}-sg-egress" }
}
