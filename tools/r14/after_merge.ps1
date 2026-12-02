<#
  Run 14: what the lead runs after EVERY merge into main (brief: "every merge is followed by an import and the camera probe").
  Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\r14\after_merge.ps1
  Steps: git log -1 (did the merge land?), Godot import, camera probe, sound locks, GG's save guard. Exit 1 on the first failure.
#>
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $root
Write-Host ("HEAD " + (git log -1 --format="%h %s"))
$dirty = git status --porcelain --untracked-files=no | Where-Object { $_ -notmatch '__pycache__|mirror_log.json' }
if ($dirty) { Write-Host "WARNING: tracked files differ from HEAD:"; $dirty | Select-Object -First 10 | ForEach-Object { Write-Host "  $_" } }

Write-Host "[import]"
$imp = & python tools\godot_slot.py --timeout 600 -- --headless --path . --import 2>&1 | Out-String
$bad = ($imp -split "`n") | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|Failed to load script|Compile Error' } | Select-Object -First 8
if ($bad) { Write-Host "IMPORT ERRORS:"; $bad | ForEach-Object { Write-Host "  $_" }; exit 1 }

Write-Host "[camera probe]"
$cam = & python tools\godot_slot.py --timeout 120 -- --headless --path . -s res://tools/r9_cam_probe.gd 2>&1 | Out-String
($cam -split "`n") | Where-Object { $_ -match 'hero|cam|PASS|FAIL|ERROR' } | Select-Object -Last 8 | ForEach-Object { Write-Host "  $_" }
if ($cam -match 'SCRIPT ERROR|FAIL') { Write-Host "CAMERA PROBE FAILED"; exit 1 }

Write-Host "[sound locks]"
& python tools\gg_locks_check.py | Select-Object -Last 2
if ($LASTEXITCODE -ne 0) { Write-Host "LOCKS FAILED"; exit 1 }

Write-Host "[GG's saves]"
& python tools\gg_save_guard.py
if ($LASTEXITCODE -ne 0) { exit 1 }
Write-Host "after_merge: OK"
