<#
  watchdog.ps1 (Run 20): a stall alarm for long unattended runs.
  Every -IntervalS seconds it reads the newest change among progress.md, the run state and git HEAD.
  If nothing changed for -StallMin minutes, it appends a loud "STALL <time>" line to progress.md (once per stall)
  and shows a Windows notification if it can. Writes its heartbeat to .godot/watchdog.log.

  Start (background):  powershell -NoProfile -ExecutionPolicy Bypass -File tools\watchdog.ps1
  Test:                 ... -IntervalS 5 -StallMin 0.2 -MaxLoops 4 -NoProgressWrite   (prints STALL, writes nothing)
  Stop:                 create .godot/watchdog.stop (it exits on the next tick), or kill the process.
#>
param(
    [int]$IntervalS = 600,
    [double]$StallMin = 20,
    [string]$RunState = 'docs\goal20\run_state.json',
    [int]$MaxLoops = 0,
    [switch]$NoProgressWrite
)
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$progress = Join-Path $root 'progress.md'
$state = Join-Path $root $RunState
$log = Join-Path $root '.godot\watchdog.log'
$stopFile = Join-Path $root '.godot\watchdog.stop'
New-Item -ItemType Directory -Force (Split-Path $log) | Out-Null
if (Test-Path $stopFile) { Remove-Item $stopFile -Force }

function Get-Newest {
    $times = @()
    foreach ($p in @($progress, $state)) { if (Test-Path $p) { $times += (Get-Item $p).LastWriteTime } }
    $headTs = (& git -C $root log -1 --format=%ct 2>$null)
    if ($headTs) { $times += [DateTimeOffset]::FromUnixTimeSeconds([int64]$headTs).LocalDateTime }
    return ($times | Sort-Object | Select-Object -Last 1)
}

function Show-Toast([string]$msg) {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $n = New-Object System.Windows.Forms.NotifyIcon
        $n.Icon = [System.Drawing.SystemIcons]::Warning
        $n.Visible = $true
        $n.ShowBalloonTip(10000, 'Calamity run STALL', $msg, [System.Windows.Forms.ToolTipIcon]::Warning)
        Start-Sleep -Seconds 11
        $n.Dispose()
        return $true
    } catch { return $false }
}

$loops = 0
$alarmedFor = $null
while ($true) {
    if (Test-Path $stopFile) { Add-Content $log "$(Get-Date -Format s) stop file seen, exiting"; break }
    $newest = Get-Newest
    $idleMin = ((Get-Date) - $newest).TotalMinutes
    Add-Content $log ("{0} newest={1:s} idle={2:N1} min" -f (Get-Date -Format s), $newest, $idleMin)
    if ($idleMin -ge $StallMin) {
        if ($alarmedFor -ne $newest) {
            $line = "- **STALL $(Get-Date -Format 'yyyy-MM-dd HH:mm')**: nothing changed in progress.md, the run state or git HEAD for $([int]$idleMin) min (watchdog)."
            Write-Host $line
            if (-not $NoProgressWrite) {
                # insert under the newest run heading (line 6) so it is seen first
                $lines = @(Get-Content $progress)
                $idx = [Array]::FindIndex($lines, [Predicate[string]]{ param($l) $l -like '## *' })
                if ($idx -ge 0) { $out = $lines[0..$idx] + '' + $line + $lines[($idx + 1)..($lines.Count - 1)] } else { $out = $lines + $line }
                Set-Content -Path $progress -Value $out -Encoding utf8
            }
            $toast = Show-Toast $line
            Add-Content $log "$(Get-Date -Format s) STALL written (toast=$toast)"
            $alarmedFor = $newest
        }
    }
    $loops++
    if ($MaxLoops -gt 0 -and $loops -ge $MaxLoops) { break }
    Start-Sleep -Seconds $IntervalS
}
