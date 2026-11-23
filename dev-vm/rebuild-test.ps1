# Nexora OpsFlow - Team Vega - DEV VM rebuild test (Redmine D1-05.3)
# Proves: vagrant destroy + vagrant up rebuild DEV with no manual steps, node Ready, host reaches VM.
# Run from the dev-vm folder:
#   powershell -ExecutionPolicy Bypass -File .\rebuild-test.ps1
# Output: rebuild-<timestamp>.log in this folder (git-ignored). Paste the summary into Redmine.

$ErrorActionPreference = "Continue"
$VmIp  = "192.168.56.10"
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$log   = "rebuild-$stamp.log"

function Say($msg) { $msg | Tee-Object -FilePath $log -Append }

Say "=== DEV VM rebuild test - start $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - host $env:COMPUTERNAME - user $env:USERNAME ==="
Say "Git commit: $(git rev-parse --short HEAD 2>$null) on branch $(git rev-parse --abbrev-ref HEAD 2>$null)"

Say "--- vagrant destroy -f ---"
vagrant destroy -f 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append

Say "--- vagrant up ---"
$sw = [Diagnostics.Stopwatch]::StartNew()
vagrant up 2>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append
$upExit = $LASTEXITCODE
$sw.Stop()
Say ("--- vagrant up exit code {0}, took {1:N1} minutes ---" -f $upExit, $sw.Elapsed.TotalMinutes)
if ($upExit -ne 0) { Say "RESULT: FAILED (vagrant up)"; exit 1 }

Say "--- kubectl get nodes -o wide (inside VM) ---"
vagrant ssh -c "kubectl get nodes -o wide; echo; k3s --version | head -1; echo; systemctl is-enabled k3s" 2>&1 |
  ForEach-Object { "$_" } | Tee-Object -FilePath $log -Append

Say "--- host -> VM reachability ---"
Test-NetConnection -ComputerName $VmIp -Port 6443 -WarningAction SilentlyContinue |
  Format-List ComputerName, RemotePort, TcpTestSucceeded | Out-String | Tee-Object -FilePath $log -Append

Say "=== end $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ==="
Say "Log file: $log"
