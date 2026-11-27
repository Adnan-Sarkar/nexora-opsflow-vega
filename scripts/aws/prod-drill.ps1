# Run a PROD release drill over SSH and keep a local log (D5-02). One passphrase prompt per run
# (two with -Upload). Run from the repository root, on the office network.
#   .\scripts\aws\prod-drill.ps1 -Upload -Action status
#   .\scripts\aws\prod-drill.ps1 -Action release -Deployment opsflow-backend -Image <ecr image> -Cause "v1.0.1 release"
#   .\scripts\aws\prod-drill.ps1 -Action scale -Deployment opsflow-backend -Replicas 4
#   .\scripts\aws\prod-drill.ps1 -Action bad-release
#   .\scripts\aws\prod-drill.ps1 -Action rollback -Deployment opsflow-backend
#   .\scripts\aws\prod-drill.ps1 -Action harden   (preStop pause - fixes 502s during rollouts)
param(
  [Parameter(Mandatory)][ValidateSet("status","release","restart","scale","bad-release","rollback","harden")][string]$Action,
  [ValidateSet("opsflow-backend","opsflow-frontend")][string]$Deployment = "opsflow-backend",
  [string]$Image = "",
  [ValidateRange(2,6)][int]$Replicas = 2,
  [string]$Cause = "",
  [switch]$Upload,
  [string]$HostIp  = "3.19.44.99",
  [string]$KeyFile = "$HOME\.ssh\nexora-vega-prod",
  [string]$User    = "ubuntu"
)
$ErrorActionPreference = "Stop"
if ($Cause -match "'") { throw "Cause must not contain a single quote" }
if ($Upload) {
  Write-Host ">>> Uploading prod-release-drill.sh to the node (passphrase)"
  scp -i $KeyFile -q "$PSScriptRoot\prod-release-drill.sh" "${User}@${HostIp}:/home/${User}/prod-release-drill.sh"
  if ($LASTEXITCODE -ne 0) { throw "upload failed" }
}
switch ($Action) {
  "release"     { if (-not $Image) { throw "-Image is required" }; $args2 = "$Deployment '$Image' '$Cause'" }
  "restart"     { $args2 = "$Deployment '$Cause'" }
  "scale"       { $args2 = "$Deployment $Replicas" }
  "bad-release" { $args2 = "opsflow-backend" }
  "rollback"    { $args2 = "$Deployment" }
  default       { $args2 = "" }
}
# kubectl writes progress/warnings to stderr; with "Stop" PowerShell 5.1 would abort on the first one
$ErrorActionPreference = "Continue"
$log = "d5-02-$Action-$(Get-Date -Format 'yyyyMMdd-HHmmss').log"
Write-Host ">>> PROD drill: $Action $args2   (log: $log)"
ssh -i $KeyFile "${User}@${HostIp}" "tr -d '\r' < /home/${User}/prod-release-drill.sh | sudo bash -s $Action $args2" 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log
