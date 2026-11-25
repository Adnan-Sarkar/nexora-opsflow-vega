# Read-only checks on the PROD node over SSH (office network only) and saves the output.
# Usage (repo root):  .\scripts\aws\prod-node-check.ps1 -HostIp 3.19.44.99
# Redmine D3-04.1 / D3-04.2 / D3-04.3
param(
  [Parameter(Mandatory = $true)][string]$HostIp,
  [string]$KeyFile = "$HOME\.ssh\nexora-vega-prod",
  [string]$User    = "ubuntu"
)
$ErrorActionPreference = "Continue"
$log  = "prod-node-check-$(Get-Date -Format 'yyyyMMdd-HHmm').log"     # *.log is git-ignored
$opts = @("-i", $KeyFile, "-o", "StrictHostKeyChecking=accept-new", "-o", "ConnectTimeout=10")

"== PROD node check $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') host=$HostIp" | Tee-Object -FilePath $log
# Wait for SSH to answer (up to ~5 min after a boot).
for ($i = 0; $i -lt 30; $i++) {
  # Test the TCP port only - a passphrase-protected key cannot log in non-interactively.
  if (Test-NetConnection -ComputerName $HostIp -Port 22 -InformationLevel Quiet -WarningAction SilentlyContinue) { break }
  Write-Host "SSH not answering yet - waiting"; Start-Sleep -Seconds 10
}
scp @opts "$PSScriptRoot\prod-node-check.sh" "${User}@${HostIp}:/tmp/prod-node-check.sh" | Out-Null
ssh @opts "$User@$HostIp" "sudo bash /tmp/prod-node-check.sh" 2>&1 | Tee-Object -FilePath $log -Append
Write-Host "`nSaved $log" -ForegroundColor Green
