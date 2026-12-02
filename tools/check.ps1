<#
  check.ps1 - the one gate every change must pass (kickoff 10.4 / 11.3).
  Steps: Godot import, script compile (typed GDScript), scene lint, pixel lint,
  Python tool tests, gdUnit4 headless tests. Logs go to .godot/check_logs/.

  Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File tools\check.ps1 [-Fast] [-Hook] [-Head] [-NoWindow] [-GdunitTimeout S]
    -Fast  skip the Godot import and gdUnit4 (quick lint + compile pass)
    -NoWindow  skip the windowed mouse check (it opens a real window and moves your cursor for about 15 s; also skipped by -Fast and -Hook)
    -Hook  Stop-hook mode: on failure print the summary to stderr and exit 2
    -GdunitTimeout S  hard kill limit for the gdUnit4 run (default 1500 s); import 600 s, script compile 300 s
    -Smoke  Run 08 B1, the merge gate (target under 5 min): import, script compile, scene + pixel lint and only the
            $SmokeSuites below (gdUnit hard limit 420 s). No Python tool tests, no window checks. Prints the total time.
#>
param([switch]$Fast, [switch]$Hook, [switch]$Head, [switch]$NoWindow, [switch]$Smoke, [int]$GdunitTimeout = 1500, [int]$ShardIndex = 0, [int]$ShardCount = 0)
# Run 20: -ShardIndex i -ShardCount n = one shard of the full gate (tools/r20/gate_shards.py writes .godot/gate_shards.json with this
# shard's suites). Shard 1 runs every step; shards 2..n run the import and their gdUnit share only.
$side = ($ShardIndex -gt 1)

# Run 08 B1: the smoke gate's suites, most important first (times from the Run 07 final gate). Edit this list, not the step.
$SmokeSuites = @(
    'r6_vanish_test',        # the hero never vanishes (sword + magic cases only, see $SmokeSkip)  ~38 s
    'r7_a0_test',            # sword hit ticks, ONE sword layer (same sword every drawing), arc follows the blade  ~16 s
    'r7_a2_test',            # the rest of the sword attacks, ATTACK KEEPS MOMENTUM, hit 3 plant  ~16 s
    'r6_a1_test',            # body / legs seam: two layers while running and swinging  ~17 s
    'r7_b0_test',            # the Esc > CHEATS page, thorns off, bow / daggers hidden  ~2 s
    'r7_b1_test',            # magic casts: full-body clips, no belt cut  ~4 s
    'r7_b2_test',            # sword specials: Spin Slash, Charged Cleave, Reaper  ~15 s
    'r7_b2_gg_test',         # GG's magic notes: running-cast legs, full-screen beam, no soft-land dust, glide  ~10 s
    'r7_main_grapple_test',  # the Terraria grapple (GRAPPLE STYLE)  ~3 s
    'r7_main_drop_test',     # Down drops through one-way platforms  ~2 s
    'r8_settings_migration_test'  # Run 08 B2: saved F2 values meet new defaults  ~1 s
)
# Cases skipped in the smoke run only (the full gate runs them): weapons hidden until after Dec 2 and the slow room variants.
$SmokeSkip = @(
    'r6_vanish_test:test_umbra_hero_never_vanishes', 'r6_vanish_test:test_sagitta_hero_never_vanishes',
    'r6_vanish_test:test_lab_ferrum_hero_never_vanishes', 'r6_vanish_test:test_lab_arcanum_hero_never_vanishes',
    'r6_vanish_test:test_lab_umbra_hero_never_vanishes', 'r6_vanish_test:test_lab_sagitta_hero_never_vanishes',
    'r6_vanish_test:test_gg_settings_arcanum_hero_never_vanishes',
    'r6_vanish_test:test_rain_room_arcanum_hero_never_vanishes', 'r6_vanish_test:test_rain_room_ferrum_hero_never_vanishes',
    'r6_vanish_test:test_bright_room_ferrum_hero_never_vanishes'
)
$totalWatch = [Diagnostics.Stopwatch]::StartNew()

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# Run 48 (REDTEAM 4): every step's output (and the -Head child's) STREAMS to its log file line by line and is read back from
# the file afterwards (Select-String streams too). Run 47's `& $body 2>&1 | Out-String` held a 2.76 GB test flood in memory
# and lost shard 2. Returns the exit code of the body's last native command.
function Invoke-ToLog([scriptblock]$body, [string]$logPath, [switch]$Echo) {
    $writer = New-Object System.IO.StreamWriter($logPath, $false, (New-Object System.Text.UTF8Encoding($true)))
    $global:LASTEXITCODE = 0
    $rc = 0
    try {
        & $body 2>&1 | ForEach-Object {
            $line = [string]$_
            $writer.WriteLine($line)
            if ($Echo) { Write-Host $line }
        }
        $rc = $LASTEXITCODE
    } finally { $writer.Close() }
    return $rc
}

# -Head: check the COMMITTED tree (HEAD) in a sibling worktree, not the working tree. Used while
# several builders share the working tree (their unfinished edits are not the main session's to
# judge). The Stop hook switches to it while .godot/night_active exists (night runs only).
if ($Hook) {
    # Stop-hook loop guard: Claude Code sends {"stop_hook_active": true} when this stop already follows a
    # blocked one. Report, but do not block twice in one turn.
    try {
        if ([Console]::IsInputRedirected) {
            $hookIn = [Console]::In.ReadToEnd()
            if ($hookIn -match '"stop_hook_active"\s*:\s*true') {
                Write-Host 'check.ps1: the stop hook already blocked once this turn; not blocking again'
                exit 0
            }
        }
    } catch {}
}
if ($Hook -and (Test-Path (Join-Path $root '.godot\night_active'))) { $Head = $true }
if ($Head) {
    $ci = Join-Path (Split-Path -Parent $root) 'calamity-demo-3-ci'
    $sha = (git -C $root rev-parse HEAD).Trim()
    # One result per commit: a stop on an unchanged HEAD reuses it instead of another 8-minute run.
    $cacheDir = Join-Path $root '.godot\check_logs'
    New-Item -ItemType Directory -Force $cacheDir | Out-Null
    $cache = Join-Path $cacheDir ('head_' + $sha + $(if ($Fast) { '_fast' } else { '' }) + '.txt')
    if ($Hook -and (Test-Path $cache)) {
        $lines = @(Get-Content $cache)
        $code = [int]$lines[0]
        if ($code -ne 0) { [Console]::Error.WriteLine("check.ps1 -Head (cached result for $sha):`n" + (($lines | Select-Object -Skip 1) -join "`n")) }
        exit $code
    }
    if (-not (Test-Path (Join-Path $ci '.git'))) {
        git -C $root worktree add --detach $ci $sha 2>&1 | Out-Null
        # Run 10: a fresh worktree needs main's import cache, or the first import fails and gdUnit crawls
        $srcGodot = Join-Path $root '.godot'
        if (Test-Path $srcGodot) { robocopy $srcGodot (Join-Path $ci '.godot') /E /XD check_logs /NFL /NDL /NJH /NJS /NP | Out-Null }
    } else {
        git -C $ci checkout --detach --force $sha 2>&1 | Out-Null
        git -C $ci clean -fdq 2>&1 | Out-Null
    }
    Write-Host "check.ps1 -Head: checking commit $sha in $ci"
    $pass = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $ci 'tools\check.ps1'))
    if ($Fast) { $pass += '-Fast' }
    if ($Smoke) { $pass += '-Smoke' }
    if ($Hook) { $pass += '-Hook' }
    if ($NoWindow) { $pass += '-NoWindow' }  # Run 10: the flags reach the child run
    $pass += @('-GdunitTimeout', "$GdunitTimeout")
    $childLog = Join-Path $cacheDir ('head_' + $sha + '_child.log')
    $code = Invoke-ToLog { & powershell @pass } $childLog
    # The child prints only its step marks and summary (each step's output is in the child's own check_logs); a cap all the same.
    if ((Get-Item -LiteralPath $childLog).Length -gt 20MB) { $childOut = (Get-Content -LiteralPath $childLog -Tail 400 -Encoding UTF8) -join "`n" }
    else { $childOut = Get-Content -LiteralPath $childLog -Raw -Encoding UTF8 }
    if ($null -eq $childOut) { $childOut = '' }
    Set-Content -Path $cache -Value ("$code`n" + $childOut) -Encoding utf8
    if ($Hook -and $code -ne 0) { [Console]::Error.WriteLine($childOut) } else { Write-Host $childOut }
    exit $code
}
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { 'C:\Godot\Godot.exe' }
$logDir = Join-Path $root '.godot\check_logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$results = New-Object System.Collections.ArrayList

# ONE Godot process at a time, machine-wide, with a hard kill timeout: every Godot run goes through
# tools\godot_slot.py (one named mutex; a crashed holder frees it; on timeout it kills Godot and its whole
# process tree and exits 124). Godot.exe is a GUI-subsystem app, godot_slot.py gives it explicit pipes and
# streams its stdout + stderr back, so the Step logs below still get everything.
function Invoke-Godot([string[]]$GodotArgs, [int]$TimeoutSec = 600) {
    & python (Join-Path $root 'tools\godot_slot.py') --exe $godot --timeout $TimeoutSec -- @GodotArgs
}

function Step([string]$name, [scriptblock]$body, [int[]]$okCodes = @(0)) {
    $log = Join-Path $logDir ($name + '.log')
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $code = Invoke-ToLog $body $log  # Run 48: streamed to the log, never held in memory
    $sw.Stop()
    $ok = $okCodes -contains $code
    # Run 08 B1: time spent queueing for the Godot slot (another session holds it) is reported apart from the step's own time.
    $wait = 0.0
    Select-String -LiteralPath $log -Pattern 'godot_slot: got the slot after ([0-9.]+)s' | ForEach-Object { $wait += [double]$_.Matches[0].Groups[1].Value }
    [void]$results.Add([pscustomobject]@{ Step = $name; Ok = $ok; Code = $code; Seconds = [math]::Round($sw.Elapsed.TotalSeconds, 1); Wait = $wait; Log = $log })
    $mark = if ($ok) { 'PASS' } else { 'FAIL' }
    $waitText = if ($wait -ge 1) { ", of which {0}s waiting for the Godot slot" -f [math]::Round($wait, 1) } else { '' }
    Write-Host ("[{0}] {1} ({2}s{3})" -f $mark, $name, [math]::Round($sw.Elapsed.TotalSeconds, 1), $waitText)
}

if (-not $Fast) {
    Step 'import' { Invoke-Godot @('--headless', '--path', $root, '--import') 600 }
}
Step 'scripts' { Invoke-Godot @('--headless', '--path', $root, '--script', 'res://tools/check_scripts.gd') 300 }
if (-not $side) { Step 'scene_lint' { python tools/scene_lint.py --quiet } }
if (-not $side -and (Test-Path (Join-Path $root 'tools\pixel_lint.py'))) {
    Step 'pixel_lint' { python tools/pixel_lint.py --quiet }
}
if (-not $side -and (Test-Path (Join-Path $root 'tools\gg_locks_check.py'))) {
    Step 'gg_locks' { python tools/gg_locks_check.py }  # Run 10 rule 1: sounds GG approved by ear never change
}
if (-not $side -and (Test-Path (Join-Path $root 'tools\r29\checks.py'))) {
    Step 'r29_checks' { python tools/r29/checks.py smoke }  # Run 29: pixel-step, gold reserve, spec vs built, text family (FAIL); one painter, line tells (WARN)
}
if (-not $side -and (Test-Path (Join-Path $root 'tools\r44\import_lint.py'))) {
    Step 'import_lint' { python tools/r44/import_lint.py --quiet }  # Run 44: a shipped PNG without a tracked .import loads as null on a clean checkout (Run 43 LEARNED 10)
}
if (-not $side -and -not $Smoke -and (Test-Path (Join-Path $root 'tools\tests'))) {
    Step 'tool_tests' { python -m unittest discover -s tools/tests -p 'test_*.py' -q }
}
if ($Smoke -and -not $Fast) {
    $smokeArgs = @('--headless', '--path', $root, '-s', '-d', '--remote-debug', 'tcp://127.0.0.1:1', 'res://addons/gdUnit4/bin/GdUnitCmdTool.gd')
    foreach ($s in $SmokeSuites) {
        if (Test-Path (Join-Path $root ('tests\' + $s + '.gd'))) { $smokeArgs += @('-a', ('res://tests/' + $s + '.gd')) }
        else { Write-Host "  smoke: suite $s not found, skipped" }
    }
    foreach ($k in $SmokeSkip) { $smokeArgs += @('-i', $k) }
    $smokeArgs += @('--ignoreHeadlessMode', '-c')
    Step 'gdunit_smoke' { Invoke-Godot $smokeArgs 420 } @(0, 101)
    $smokeStats = @(Select-String -LiteralPath $results[$results.Count - 1].Log -Pattern 'Overall Summary:|Executed test suites' | ForEach-Object { $_.Line -replace "\x1b\[[0-9;]*m", '' })
    Write-Host ("  smoke: {0} suites listed; {1}" -f $SmokeSuites.Count, $(if ($smokeStats.Count -gt 0) { ($smokeStats | ForEach-Object { $_.Trim() }) -join '; ' } else { 'no gdUnit summary line' }))
}
if (-not $Fast -and -not $Smoke) {
    # gdUnit4: 0 = pass, 101 = pass with warnings (e.g. orphans)
    $gdArgs = @('--headless', '--path', $root, '-s', '-d', '--remote-debug', 'tcp://127.0.0.1:1', 'res://addons/gdUnit4/bin/GdUnitCmdTool.gd')
    $planFile = Join-Path $root '.godot\gate_shards.json'
    if ($ShardIndex -gt 0 -and (Test-Path $planFile)) {
        $plan = Get-Content $planFile -Raw | ConvertFrom-Json
        foreach ($s in $plan.suites) { $gdArgs += @('-a', ('res://tests/' + $s + '.gd')) }
        Write-Host ("  gdunit shard {0}/{1}: {2} suites" -f $ShardIndex, $ShardCount, @($plan.suites).Count)
    } else { $gdArgs += @('-a', 'res://tests') }
    $gdArgs += @('--ignoreHeadlessMode', '-c')
    Step 'gdunit' { Invoke-Godot $gdArgs $GdunitTimeout } @(0, 101)
}

if (-not $side -and -not $Fast -and -not $Smoke -and -not $Hook -and -not $NoWindow) {
    # Day 02: the REAL mouse path in a REAL window (Input.warp_mouse, no mouse_override). gdUnit runs headless and cannot do this.
    # Exit 2 = no mouse event reached the window (hidden, covered, no desktop): an environment problem, shown as WARN, not a failure.
    Step 'mouse_window' { Invoke-Godot @('--path', $root, '-s', 'res://tools/mouse_window_check.gd') 60 } @(0, 2)
    if ($results[$results.Count - 1].Code -eq 2) {
        Write-Host '  WARN: mouse_window saw no mouse events (window hidden or no desktop): the aim was NOT checked in a window this run'
    }
    # Run 06 C0: the Esc menu with the REAL mouse (GG, 8 Nov: "clicking a button with the mouse does nothing; only Enter works").
    # Exit 2 = no mouse event reached the window: WARN, not a failure.
    Step 'menu_mouse_window' { Invoke-Godot @('--path', $root, '-s', 'res://tools/menu_mouse_window_check.gd') 90 } @(0, 2)
    if ($results[$results.Count - 1].Code -eq 2) {
        Write-Host '  WARN: menu_mouse_window saw no mouse events: the Esc menu clicks were NOT checked in a window this run'
    }
    # Run 06 C2/C3: the grimoire skill screen and the TEST MODE rows with the REAL mouse. Exit 2 = no mouse event reached the window: WARN.
    Step 'tree_mouse_window' { Invoke-Godot @('--path', $root, 'res://tools/tree_mouse_window_check.tscn') 120 } @(0, 2)
    if ($results[$results.Count - 1].Code -eq 2) {
        Write-Host '  WARN: tree_mouse_window saw no mouse events: the skill screen clicks were NOT checked in a window this run'
    }
    # Run 04B B6: the window keeps its mode and size across room changes (GG: "the window shrinks when I press Q at a door").
    # Exit 2 = no window (headless / no desktop): WARN, not a failure.
    Step 'window_keep' { Invoke-Godot @('--path', $root, '-s', 'res://tools/window_keep_check.gd') 200 } @(0, 2)  # Run 48: 100 -> 200 s (the check's own watchdog is 170 s)
    if ($results[$results.Count - 1].Code -eq 2) {
        Write-Host '  WARN: window_keep had no window: the room-change window check did NOT run this run'
    }
}

$failed = @($results | Where-Object { -not $_.Ok })
$totalWatch.Stop()
$mode = if ($Smoke) { 'smoke' } elseif ($Fast) { 'fast' } else { 'full' }
$waitAll = ($results | Measure-Object -Property Wait -Sum).Sum
if ($null -eq $waitAll) { $waitAll = 0.0 }
$totalText = "{0} mode, total {1}s ({2:N1} min)" -f $mode, [math]::Round($totalWatch.Elapsed.TotalSeconds, 1), $totalWatch.Elapsed.TotalMinutes
if ($waitAll -ge 1) {
    $totalText += ", {0}s without the {1}s spent waiting for the Godot slot" -f [math]::Round($totalWatch.Elapsed.TotalSeconds - $waitAll, 1), [math]::Round($waitAll, 1)
}
Write-Host ''
if ($failed.Count -eq 0) {
    Write-Host ("check.ps1: ALL GREEN ({0} steps; {1})" -f $results.Count, $totalText)
    exit 0
}
$msg = "check.ps1: {0} step(s) FAILED: {1} ({2})`n" -f $failed.Count, (($failed | ForEach-Object { $_.Step }) -join ', '), $totalText
foreach ($f in $failed) {
    $tail = (Select-String -LiteralPath $f.Log -Pattern 'FAIL|ERROR|Error|failed|FAILED|Traceback|assert|TIMEOUT' | Select-Object -Last 12 | ForEach-Object { $_.Line }) -join "`n"
    $msg += "--- {0} (exit {1}, log {2})`n{3}`n" -f $f.Step, $f.Code, $f.Log, $tail
}
if ($Hook) {
    [Console]::Error.WriteLine($msg)
    exit 2
}
Write-Host $msg
exit 1
