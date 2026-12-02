<#
  record.ps1 - Run 34 lane T (GG: "a fast way to replay and record any part of the game"): a clean 60 fps take of one beat of BEGIN, for the trailer.

  Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File tools\record.ps1 <beat> <seconds> [route] [-Aim] [-KeepFrames]
    <beat>     an id of data/test/jumps.json (home, town, forest_edge, forest_pit, deep_mid, sapheart, ...), or "take" to use the beat written in
               a recorded tape. Beats past the Hall's gate (cairnspire, hall, desire_*, ending_*) are refused: captures stop at the Hall's gate.
    <seconds>  the take's length, 1 to 120; 0 = the route tape's own length
    [route]    a tape in data/test/routes/<route>.json that plays the beat (default: data/test/routes/<beat>.json when it exists, else he stands
               still); "none" = stand still; or the PATH of a tape you recorded live (in test mode every JUMP TO starts recording your inputs;
               F9 saves them to the game's user\tapes\rec_*.json; the beat is in the tape): your play, replayed clean at 60 fps
    -Aim       keep the aim cross in the picture (RECORD > ON + AIM); default: no cross, no OS cursor
    -KeepFrames  keep the lossless 640x360 PNG frames beside the mp4

  What it does: runs Godot (through tools\godot_slot.py: one Godot at a time, a 300 s kill timeout, its own user:// so GG's saves are never
  touched) with Movie Maker (--write-movie, --fixed-fps 60: non-real-time, so the take is smooth whatever the machine) on the title with
  `--jump=<beat> --take=<seconds> --route=<route>`. TestTools jumps to the beat, turns RECORD on (every test overlay, toast and mark hidden),
  plays the route and quits after <seconds>. Then ffmpeg scales the native 640x360 frames x3 with NEAREST to 1920x1080 (every game pixel an exact
  3x3 block) into captures\<beat>_<stamp>.mp4. captures\ is git-ignored. No audio (the Dummy driver, like tools\capture.py): lay the music in the editor.
#>
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Beat,
    [Parameter(Mandatory = $true, Position = 1)][double]$Seconds,
    [Parameter(Position = 2)][string]$Route = '',
    [switch]$Aim,
    [switch]$KeepFrames,
    [string]$Class = '' 
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$slot = Join-Path $root 'tools\godot_slot.py'

$jumps = Get-Content (Join-Path $root 'data\test\jumps.json') -Raw | ConvertFrom-Json
$ids = @($jumps.beats | ForEach-Object { $_.id })
$routeFile = ''  # a tape file the player recorded (a path), copied beside the take: the original is only read
if ($Route -ne '' -and $Route -ne 'none' -and (Test-Path -LiteralPath $Route -PathType Leaf)) { $routeFile = (Resolve-Path -LiteralPath $Route).Path }
$tape = $null
if ($routeFile -ne '') { $tape = Get-Content -LiteralPath $routeFile -Raw | ConvertFrom-Json }
if ($Beat -eq 'take') {
    if (-not $tape -or -not $tape.jump) { Write-Host 'record: "take" needs a recorded tape (third argument) that names its beat'; exit 2 }
    $Beat = [string]$tape.jump
}
if ($ids -notcontains $Beat) { Write-Host ("record: no beat '{0}'. Beats: {1}" -f $Beat, ($ids -join ', ')); exit 2 }
$beatRow = $jumps.beats | Where-Object { $_.id -eq $Beat } | Select-Object -First 1
if ($beatRow.no_capture) { Write-Host "record: '$Beat' is past the Hall's gate: captures stop there (GG). Nothing was recorded."; exit 6 }
if ($Seconds -le 0 -and $tape) { $Seconds = [math]::Ceiling([double]$tape.length / 60.0) }
if ($Seconds -lt 1 -or $Seconds -gt 120) { Write-Host 'record: <seconds> must be 1 to 120 (0 = a recorded tape''s own length)'; exit 2 }
if ($routeFile -eq '') {
    if ($Route -eq '') { if (Test-Path (Join-Path $root "data\test\routes\$Beat.json")) { $Route = $Beat } }
    if ($Route -eq 'none') { $Route = '' }
    if ($Route -ne '' -and -not (Test-Path (Join-Path $root "data\test\routes\$Route.json"))) { Write-Host "record: no route data\test\routes\$Route.json"; exit 2 }
}
if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue)) { Write-Host 'record: ffmpeg is not on PATH'; exit 3 }

$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$dir = Join-Path $root "captures\${Beat}_$stamp"
$frames = Join-Path $dir 'frames'
New-Item -ItemType Directory -Force $frames | Out-Null
$log = Join-Path $dir 'godot.log'

$user = @("--jump=$Beat", "--take=$Seconds")
if ($routeFile -ne '') { Copy-Item -LiteralPath $routeFile (Join-Path $dir 'take.json'); $Route = (Join-Path $dir 'take.json') }
if ($Route -ne '') { $user += "--route=$Route" }
if ($Aim) { $user += '--aim' }
if ($Class -ne '') { $user += "--class=$Class" }  # Run 35 U: the awakening's pick for this take (sword, magic or bow)
$cap = [int](($Seconds + 40) * 60)  # a safety stop; TestTools quits by itself at the end of the take
$godotArgs = @($slot, '--timeout', '300', '--', '--path', $root, '--write-movie', (Join-Path $frames 'f.png'), '--fixed-fps', '60',
    '--resolution', '640x360', '--windowed', '--audio-driver', 'Dummy', '--quit-after', "$cap", 'res://rooms/showcase/title.tscn', '--') + $user
Write-Host ("record: {0} for {1} s (route: {2}) ..." -f $Beat, $Seconds, $(if ($Route) { $Route } else { 'none' }))
$sw = [Diagnostics.Stopwatch]::StartNew()
& python @godotArgs *> $log
Write-Host ("record: Godot done in {0:N0} s (exit {1})" -f $sw.Elapsed.TotalSeconds, $LASTEXITCODE)

$m = Select-String -Path $log -Pattern 'RECORD_START (\d+)' | Select-Object -First 1
if (-not $m) { Write-Host "record: the take never started (see $log)"; exit 4 }
$start = [int]$m.Matches[0].Groups[1].Value
$first = Get-ChildItem $frames -Filter 'f*.png' | Sort-Object Name | Select-Object -First 1
if (-not $first) { Write-Host 'record: Godot wrote no frames'; exit 4 }
$count = [int]($Seconds * 60)
$out = Join-Path $root "captures\${Beat}_$stamp.mp4"
& ffmpeg -y -hide_banner -loglevel error -framerate 60 -start_number $start -i (Join-Path $frames 'f%08d.png') -frames:v $count `
    -vf 'scale=iw*3:ih*3:flags=neighbor' -c:v libx264 -preset slow -crf 14 -pix_fmt yuv420p $out
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $out)) { Write-Host 'record: ffmpeg failed'; exit 5 }
if (-not $KeepFrames) { Remove-Item $frames -Recurse -Force }
$kb = [int]((Get-Item $out).Length / 1KB)
Write-Host ("record: {0} ({1} KB, {2} frames, 1920x1080, 60 fps)" -f $out, $kb, $count)
