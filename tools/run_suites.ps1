# Run 09 (lead): run named gdUnit suites through the one Godot slot. Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\run_suites.ps1 r9_main_v22_test r7_b1_test [-Root <worktree>] [-TimeoutSec 900]
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)][string[]]$Suites,
    [string]$Root = '',
    [int]$TimeoutSec = 900
)
if ($Root -eq '') { $Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path) }
$a = @('--headless', '--path', $Root, '-s', '-d', '--remote-debug', 'tcp://127.0.0.1:1', 'res://addons/gdUnit4/bin/GdUnitCmdTool.gd')
foreach ($s in $Suites) { $a += @('-a', ('res://tests/' + $s + '.gd')) }
$a += @('--ignoreHeadlessMode', '-c')
$out = & python (Join-Path $Root 'tools\godot_slot.py') --timeout $TimeoutSec -- @a 2>&1 | Out-String
$out -split "`n" | Where-Object { $_ -match 'FAILED|failed|Overall Summary|Executed test suites|PASSED|ERROR|SCRIPT ERROR|R9 |assert|Expect' } | Select-Object -First 80
