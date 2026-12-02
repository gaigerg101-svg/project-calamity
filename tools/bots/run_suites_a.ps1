# Run 16 lane A: run test suites one after another in lane A's Godot slot and print one line per test.
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\bots\run_suites_a.ps1 r16_a_lunge_test r15_a_test
param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Suites)
Set-Location (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
$env:CALAMITY_GODOT_SLOT = 'Local\CalamityGodotR16A'
foreach ($s in $Suites) {
    $out = Join-Path $env:TEMP ("r16a_" + $s + ".txt")
    python tools/godot_slot.py --timeout 420 -- --headless --path . -s -d --remote-debug tcp://127.0.0.1:1 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a "res://tests/$s.gd" --ignoreHeadlessMode -c *> $out
    "== $s exit $LASTEXITCODE"
    Select-String -Path $out -Pattern "SCRIPT ERROR|Parse Error|FAILED|Overall Summary| at '|Invalid " | Select-Object -First 40 | ForEach-Object { ($_.Line -replace '\x1b\[[0-9;]*m', '').Trim() }
}
Get-Date -Format "HH:mm:ss"
