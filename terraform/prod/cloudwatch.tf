# CloudWatch Log Group (short 7-day retention) and EC2 Alarms. Redmine D4-03.1, D4-03.2

resource "aws_cloudwatch_log_group" "backend" {
  name              = "/nexora/${local.team}/opsflow-prod-backend"
  retention_in_days = 7

  tags = {
    Name = "${local.name_prefix}-backend-logs"
  }
}

# Mandatory automatic EC2 recovery alarm on system status check failure (D4-03.2).
resource "aws_cloudwatch_metric_alarm" "ec2_auto_recovery" {
  alarm_name          = "${local.name_prefix}-status-check-recovery"
  alarm_description   = "Triggers automatic EC2 recovery if StatusCheckFailed_System >= 1 for 2 consecutive minutes."
  namespace           = "AWS/EC2"
  metric_name         = "StatusCheckFailed_System"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    InstanceId = aws_instance.prod.id
  }

  alarm_actions = ["arn:aws:automate:${var.region}:ec2:recover"]

  tags = {
    Name = "${local.name_prefix}-status-check-recovery"
  }
}

# Justified second alarm: high CPU utilization on t3a.medium (standard CPU credits).
resource "aws_cloudwatch_metric_alarm" "ec2_high_cpu" {
  alarm_name          = "${local.name_prefix}-high-cpu"
  alarm_description   = "Alerts when PROD EC2 CPUUtilization exceeds 80% for 10 minutes (2x 5-min basic monitoring periods)."
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 2
  threshold           = 80
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "missing"

  dimensions = {
    InstanceId = aws_instance.prod.id
  }

  tags = {
    Name = "${local.name_prefix}-high-cpu"
  }
}
