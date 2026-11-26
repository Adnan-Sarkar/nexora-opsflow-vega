# Deploy the PROD metrics collector from the laptop over SSH (key + passphrase; 2 prompts).
# Run from the repository root in PowerShell:   .\monitoring\scripts\deploy-prod.ps1
# Redmine D4-04.2. Prerequisites: monitoring\.secrets created by make-secrets.sh (in the DEV VM),
# and the Terraform metrics rule (port 30909 from the office /32) applied.
param(
  [string]$HostIp  = "3.19.44.99",
  [string]$KeyFile = "$HOME\.ssh\nexora-vega-prod",
  [string]$User    = "ubuntu"
)
$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$mon  = Join-Path $repo "monitoring"
$sec  = Join-Path $mon ".secrets"
foreach ($f in "prod-tls.crt","prod-tls.key","prod-web-config.yml") {
  if (-not (Test-Path (Join-Path $sec $f))) { throw "Missing monitoring\.secrets\$f - run make-secrets.sh in the DEV VM first" }
}

# Stage manifests + secrets + the remote script in one folder -> one scp, one ssh.
$name  = "vega-mon-" + (Get-Date -Format "yyyyMMddHHmmss")
$stage = Join-Path $env:TEMP $name
New-Item -ItemType Directory -Path "$stage\secrets" -Force | Out-Null
Copy-Item "$mon\prod\*.yaml" $stage
Copy-Item "$mon\scripts\apply-prod.sh" $stage
Copy-Item "$sec\prod-tls.crt","$sec\prod-tls.key","$sec\prod-web-config.yml" "$stage\secrets"

try {
  Write-Host ">>> Uploading to ${User}@${HostIp}:/tmp/$name (enter your key passphrase)"
  scp -i $KeyFile -r -q $stage "${User}@${HostIp}:/tmp/$name"
  if ($LASTEXITCODE -ne 0) { throw "scp failed" }

  Write-Host ">>> Applying on PROD (enter your key passphrase again)"
  ssh -i $KeyFile "${User}@${HostIp}" "chmod -R go-rwx /tmp/$name && tr -d '\r' < /tmp/$name/apply-prod.sh | sudo bash -s /tmp/$name"
  if ($LASTEXITCODE -ne 0) { throw "remote apply failed" }
} finally {
  Remove-Item -Recurse -Force $stage      # no copy of the key left in TEMP
}
Write-Host ">>> PROD collector deployed. Next, in the DEV VM: bash /opsflow/monitoring/scripts/check-targets.sh"
