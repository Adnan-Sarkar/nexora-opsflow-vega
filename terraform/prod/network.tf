# PROD network: own VPC, one public subnet in one AZ, internet gateway, route table.
# No NAT / VPN / load balancer (blocked, Guidelines 3.3). Redmine D3-03.2
resource "aws_vpc" "prod" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "${local.name_prefix}-vpc" }
}

# Lock down the VPC's default security group (nothing uses it; no rules = deny all).
resource "aws_default_security_group" "prod" {
  vpc_id = aws_vpc.prod.id
  tags   = { Name = "${local.name_prefix}-default-sg-locked" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.prod.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 1) # e.g. 10.x.1.0/24
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false # the instance gets the Elastic IP instead (no second public address)
  tags                    = { Name = "${local.name_prefix}-public-subnet" }
}

resource "aws_internet_gateway" "prod" {
  vpc_id = aws_vpc.prod.id
  tags   = { Name = "${local.name_prefix}-igw" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.prod.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.prod.id
  }
  tags = { Name = "${local.name_prefix}-public-rt" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}
