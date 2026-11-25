# D3-04.2 reboot test: reboot the PROD instance and prove K3s comes back Ready with no manual steps.
# Usage (repo root):  .\scripts\aws\prod-reboot-test.ps1 -InstanceId i-0123... -HostIp 3.19.44.99
param(
  [Parameter(Mandatory = $true)][string]$InstanceId,
  [Parameter(Mandatory = $true)][string]$HostIp,
  [string]$AwsProfile = "nexora",
  [string]$Region     = "us-east-2"
)
$ErrorActionPreference = "Continue"
$log = "prod-reboot-test-$(Get-Date -Format 'yyyyMMdd-HHmm').log"
function Say($m) { "[$(Get-Date -Format 'HH:mm:ss')] $m" | Tee-Object -FilePath $log -Append }

Say "Reboot test start - instance $InstanceId ($HostIp)"
aws ec2 reboot-instances --instance-ids $InstanceId --profile $AwsProfile --region $Region
$t0 = Get-Date
Say "Reboot requested; waiting 60 s, then for EC2 status checks OK"
Start-Sleep -Seconds 60
aws ec2 wait instance-status-ok --instance-ids $InstanceId --profile $AwsProfile --region $Region
Say "Instance status OK after $([math]::Round(((Get-Date)-$t0).TotalSeconds)) s - checking K3s over SSH"
& "$PSScriptRoot\prod-node-check.ps1" -HostIp $HostIp | Tee-Object -FilePath $log -Append
Say "Reboot test finished - total $([math]::Round(((Get-Date)-$t0).TotalSeconds)) s"
Write-Host "Evidence: $log" -ForegroundColor Green
