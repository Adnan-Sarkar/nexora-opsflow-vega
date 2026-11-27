# Redmine D3-03
output "vpc_id" { value = aws_vpc.prod.id }
output "vpc_cidr" { value = aws_vpc.prod.cidr_block }
output "public_subnet_id" { value = aws_subnet.public.id }
output "public_subnet_cidr" { value = aws_subnet.public.cidr_block }
output "availability_zone" { value = aws_subnet.public.availability_zone }
output "security_group_id" { value = aws_security_group.prod.id }
output "ec2_role_arn" { value = aws_iam_role.ec2.arn }
output "ec2_instance_profile" { value = aws_iam_instance_profile.ec2.name }

output "backup_bucket" { value = aws_s3_bucket.backups.bucket }
