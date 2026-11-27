# User-side availability probe for PROD (D5-02): calls OpsFlow through the real path
# (Elastic IP -> Traefik -> frontend nginx -> backend) every 250 ms and records every failure.
# Run it in its own PowerShell window BEFORE a release/scale/rollback; press  q  to stop and save the summary
# (or use -DurationSeconds). Every request is also written to the CSV as it happens.
#   .\scripts\aws\availability-probe.ps1
#   .\scripts\aws\availability-probe.ps1 -Url http://3.19.44.99/api/products -IntervalMs 500
param(
  [string]$Url = "http://3.19.44.99/api/version",
  [int]$IntervalMs = 250,
  [int]$TimeoutSec = 3,
  [int]$DurationSeconds = 0
)
Add-Type -AssemblyName System.Net.Http
$client = New-Object System.Net.Http.HttpClient
$client.Timeout = [TimeSpan]::FromSeconds($TimeoutSec)
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$csv = "d5-02-probe-$stamp.csv"
"utc,status,ms,version" | Out-File $csv -Encoding ascii
$total = 0; $ok = 0; $fail = 0; $streak = 0; $maxStreak = 0; $failStart = $null; $windows = @()
$versions = [ordered]@{}
$start = [DateTime]::UtcNow
Write-Host ">>> Probing $Url every $IntervalMs ms - press q to stop and save the summary"
try {
  while ($true) {
    if ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Q') { break }
    if ($DurationSeconds -gt 0 -and ([DateTime]::UtcNow - $start).TotalSeconds -ge $DurationSeconds) { break }
    $t = [DateTime]::UtcNow; $sw = [Diagnostics.Stopwatch]::StartNew(); $code = "ERR"; $ver = ""
    try {
      $resp = $client.GetAsync($Url).GetAwaiter().GetResult()
      $code = [int]$resp.StatusCode
      $body = $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult()
      try { $ver = ($body | ConvertFrom-Json).version } catch { $ver = "" }
    } catch { $code = "ERR" }
    $ms = $sw.ElapsedMilliseconds; $total++
    "{0:o},{1},{2},{3}" -f $t, $code, $ms, $ver | Out-File $csv -Append -Encoding ascii
    if ($code -is [int] -and $code -ge 200 -and $code -lt 400) {
      $ok++
      if ($streak -gt 0) { $windows += ("{0:HH:mm:ss.fff}-{1:HH:mm:ss.fff} ({2} failed)" -f $failStart, $t, $streak) }
      $streak = 0
      if ($ver -and -not $versions.Contains($ver)) { $versions[$ver] = $t; Write-Host ("`n  {0:HH:mm:ss} UTC  version seen: {1}" -f $t, $ver) }
    } else {
      $fail++; if ($streak -eq 0) { $failStart = $t }; $streak++
      if ($streak -gt $maxStreak) { $maxStreak = $streak }
      Write-Host ("`n  {0:HH:mm:ss.fff} UTC  FAILED: {1} ({2} ms)" -f $t, $code, $ms) -ForegroundColor Red
    }
    Write-Host -NoNewline ("`r  requests {0}  ok {1}  failed {2}   " -f $total, $ok, $fail)
    $wait = $IntervalMs - $ms; if ($wait -gt 0) { Start-Sleep -Milliseconds $wait }
  }
} finally {
  $end = [DateTime]::UtcNow
  if ($streak -gt 0) { $windows += ("{0:HH:mm:ss.fff}-open ({1} failed)" -f $failStart, $streak) }
  $pct = if ($total) { [math]::Round(100 * $ok / $total, 3) } else { 0 }
  $summary = @(
    "", "=== Availability probe summary ===",
    ("URL              : {0}" -f $Url),
    ("Window (UTC)     : {0:HH:mm:ss} - {1:HH:mm:ss}  ({2:N0} s)" -f $start, $end, ($end - $start).TotalSeconds),
    ("Requests         : {0}   ok {1}   failed {2}   success {3}%" -f $total, $ok, $fail, $pct),
    ("Longest failure  : {0} consecutive requests" -f $maxStreak),
    ("Failure windows  : {0}" -f $(if ($windows) { $windows -join '; ' } else { 'none' })),
    ("Versions seen    : {0}" -f (($versions.GetEnumerator() | ForEach-Object { "{0} (first {1:HH:mm:ss})" -f $_.Key, $_.Value }) -join ', ')),
    ("CSV              : {0}" -f $csv),
    ("RESULT           : {0}" -f $(if ($fail -eq 0) { 'ZERO DOWNTIME - no failed request' } else { "$fail failed request(s) - see windows" }))
  )
  $summary | Tee-Object -FilePath "d5-02-probe-$stamp-summary.log"
  $client.Dispose()
}
