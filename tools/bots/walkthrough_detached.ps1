<#
  Run 17 lead: the walkthrough, detached (a shell call dies at 10 min; a long Fall can take longer).
  Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\bots\walkthrough_detached.ps1 -Build b1 [-Max 900]
  Writes proofs/r19/walk_<build>.log; the result is the last lines of it (RESULT ...).
#>
param([string]$Build = "local", [int]$Max = 900, [string]$Choice = "killed")
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$log = Join-Path $root "proofs\r19\walk_$Build.log"
$env:CALAMITY_GODOT_SLOT = 'Local\CalamityGodotR19Lead'
Start-Process -FilePath python -ArgumentList @("tools/bots/walkthrough.py", "--build=$Build", "--max=$Max", "--timeout=$($Max + 120)", "--choice=$Choice") -WorkingDirectory $root -RedirectStandardOutput $log -RedirectStandardError "$log.err" -WindowStyle Hidden
Write-Host "started; log $log"
