# Run 20: the lane check (see tools/r20/lane_check.py). Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\r20\lane_check.ps1 <a|b|c|lead> [--choice=spared] [--no-walk] [--tests=x_test]
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
python (Join-Path $root 'tools\r20\lane_check.py') @args
exit $LASTEXITCODE
