<#
  export_exe.ps1 - Run 08 B3: one-click Windows build. Writes builds\calamity_r8.exe (the game, pack embedded; a -Debug
  build also writes calamity_r8.console.exe, the same game with a log window). builds\ is git-ignored.

  Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File tools\export_exe.ps1 [-Out builds\x.exe] [-Debug] [-NoCheck] [-Window]
    -Debug    a debug build (slower, more checks) instead of the release build
    -NoCheck  do not start the .exe after the export
    -Window   the start check opens the real window for about 5 s (default: headless, nothing appears on screen)

  Every Godot run goes through tools\godot_slot.py (ONE Godot at a time, hard kill timeout): the export 600 s,
  the start check 60 s. The start check runs the exported game for 300 ticks with the PixelLab hero body forced on
  (headless runs default to the old rig) and fails on any SCRIPT ERROR / ERROR line or a non-zero exit.
  Needs the Godot 4.7.2 export templates (%APPDATA%\Godot\export_templates\4.7.2.stable). If they are missing this
  script stops and prints how to install them; it never downloads anything.
#>
param([string]$Out = 'builds\ProjectCalamity_showcase.exe', [switch]$Debug, [switch]$NoCheck, [switch]$Window)

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { 'C:\Godot\Godot.exe' }
$slot = Join-Path $root 'tools\godot_slot.py'
$sw = [Diagnostics.Stopwatch]::StartNew()

$tplDir = Join-Path $env:APPDATA 'Godot\export_templates\4.7.2.stable'
$tpl = Join-Path $tplDir $(if ($Debug) { 'windows_debug_x86_64.exe' } else { 'windows_release_x86_64.exe' })
if (-not (Test-Path $tpl)) {
    Write-Host "export_exe: the Godot 4.7.2 export templates are not installed ($tpl missing). Nothing was downloaded."
    Write-Host '  1. Open the project in Godot 4.7.2 (C:\Godot\Godot.exe), menu Editor > Manage Export Templates.'
    Write-Host '  2. Click Download and Install (official mirror, free, about 1 GB) and wait for "Installed".'
    Write-Host '  3. Close Godot and run this script again: powershell -File tools\export_exe.ps1'
    exit 3
}

# Run 19 C: every Godot run goes through godot_slot.py, which moves APPDATA to calamity-userdirs\<checkout folder> (GG's saves are never
# touched, Run 14), so Godot looked for the export templates THERE and the export failed ("No export template found"). A directory
# junction from the isolated folder to the real templates fixes it with no copy (nothing is written in GG's folder; the templates are only read).
$udRoot = if ($env:CALAMITY_USER_DIRS) { $env:CALAMITY_USER_DIRS } else { 'C:\Users\gaige\calamity-userdirs' }
$tag = if ($env:CALAMITY_USER_TAG) { $env:CALAMITY_USER_TAG } else { Split-Path $root -Leaf }
$tag = ($tag.ToCharArray() | ForEach-Object { if ([char]::IsLetterOrDigit($_) -or '-_.'.Contains([string]$_)) { $_ } else { '_' } }) -join ''
$isoTpl = Join-Path $udRoot (Join-Path $tag 'Godot\export_templates\4.7.2.stable')
if (-not (Test-Path $isoTpl)) {
    New-Item -ItemType Directory -Force (Split-Path -Parent $isoTpl) | Out-Null
    New-Item -ItemType Junction -Path $isoTpl -Target $tplDir | Out-Null
    Write-Host "export_exe: linked the export templates into the isolated user folder ($isoTpl)"
}

$outAbs = Join-Path $root $Out
New-Item -ItemType Directory -Force (Split-Path -Parent $outAbs) | Out-Null
$mode = if ($Debug) { '--export-debug' } else { '--export-release' }
Write-Host "export_exe: exporting 'Windows Desktop' ($mode) to $Out"
$log = & python $slot --exe $godot --timeout 600 -- --headless --path $root $mode 'Windows Desktop' $outAbs 2>&1 | Out-String
$code = $LASTEXITCODE
$logDir = Join-Path $root '.godot\check_logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
Set-Content -Path (Join-Path $logDir 'export_exe.log') -Value $log -Encoding utf8
if ($code -ne 0 -or -not (Test-Path $outAbs)) {
    Write-Host ($log -split "`r?`n" | Where-Object { $_ -match 'ERROR|Error|error|TIMEOUT' } | Select-Object -Last 15 | Out-String)
    Write-Host "export_exe: FAILED (exit $code, log .godot\check_logs\export_exe.log)"
    exit 1
}
$mb = [math]::Round((Get-Item $outAbs).Length / 1MB, 1)
Write-Host ("export_exe: wrote {0} ({1} MB) in {2}s" -f $Out, $mb, [math]::Round($sw.Elapsed.TotalSeconds, 1))

if ($NoCheck) { exit 0 }
# The start check: the exported game boots, loads its first room and runs 300 ticks with no script error.
$console = [IO.Path]::ChangeExtension($outAbs, '.console.exe')
$exe = if (Test-Path $console) { $console } else { $outAbs }
$runArgs = @('--quit-after', '300', '--', '--f2.hero_body_new=on')  # the user arg only sets the row for this run, nothing is saved
if (-not $Window) { $runArgs = @('--headless') + $runArgs }
$run = & python $slot --exe $exe --timeout 60 -- @runArgs 2>&1 | Out-String
$rcode = $LASTEXITCODE
Set-Content -Path (Join-Path $logDir 'export_exe_run.log') -Value $run -Encoding utf8
$bad = @($run -split "`r?`n" | Where-Object { $_ -match 'SCRIPT ERROR|^ERROR|Parse Error|TIMEOUT' })
if ($rcode -ne 0 -or $bad.Count -gt 0) {
    Write-Host ($bad | Select-Object -First 15 | Out-String)
    Write-Host "export_exe: the .exe did NOT start cleanly (exit $rcode, $($bad.Count) error line(s), log .godot\check_logs\export_exe_run.log)"
    exit 2
}
Write-Host ("export_exe: the .exe started and ran 300 ticks with no error ({0}). Total {1}s" -f $(if ($Window) { 'window' } else { 'headless' }), [math]::Round($sw.Elapsed.TotalSeconds, 1))
exit 0
