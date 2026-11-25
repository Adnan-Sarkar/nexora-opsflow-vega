# PROD node: one EC2 instance + gp3 root volume + Elastic IP; K3s installed automatically at first boot.
# Redmine D3-04.1
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# Elastic IP first, so its address can go into the K3s certificate (--tls-san) and stays the same
# across stop/start (Jenkins, monitoring and security-group rules keep working - Guidelines 4.4).
resource "aws_eip" "prod" {
  domain = "vpc"
  tags   = { Name = "${local.name_prefix}-eip" }
}

# EC2 key pair from the first team PUBLIC key (private key stays on the engineer's laptop).
resource "aws_key_pair" "prod" {
  key_name   = "${local.name_prefix}-key"
  public_key = var.ssh_public_keys[0]
  tags       = { Name = "${local.name_prefix}-key" }
}

resource "aws_instance" "prod" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.prod.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2.name
  key_name               = aws_key_pair.prod.key_name # SSH key pair (keys in vega.auto.tfvars)
  monitoring             = false                      # basic metrics only (Guidelines 8.1)

  credit_specification {
    cpu_credits = "standard" # unlimited mode can add charges (Guidelines 4.3)
  }

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 1          # pods cannot borrow the node's role credentials
    http_endpoint               = "enabled"
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_gb
    encrypted             = true
    delete_on_termination = true # terraform destroy leaves no orphan volume (Guidelines 4.4)
    tags                  = { Name = "${local.name_prefix}-root" }
  }

  user_data = templatefile("${path.module}/templates/user-data.sh.tftpl", {
    k3s_version = var.k3s_version
    public_ip   = aws_eip.prod.public_ip
    node_name   = "${local.name_prefix}-node"
    ssh_keys    = join("\n", var.ssh_public_keys)
  })

  tags = { Name = "${local.name_prefix}-node" }

  lifecycle {
    # A newer Ubuntu AMI must not silently replace the running node; rebuilds pick it up deliberately.
    ignore_changes = [ami]
  }

  depends_on = [aws_route_table_association.public]
}

resource "aws_eip_association" "prod" {
  instance_id   = aws_instance.prod.id
  allocation_id = aws_eip.prod.id
}

output "instance_id" { value = aws_instance.prod.id }
output "instance_type" { value = aws_instance.prod.instance_type }
output "public_ip" { value = aws_eip.prod.public_ip }
output "ami_id" { value = aws_instance.prod.ami }
output "ssh_command" {
  value = "ssh -i $HOME/.ssh/nexora-vega-prod ubuntu@${aws_eip.prod.public_ip}"
}
