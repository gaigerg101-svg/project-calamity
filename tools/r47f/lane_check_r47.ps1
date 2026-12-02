# Run 47 lane F: the lane check that sees Desire (a --start=desire_N walk + the clip check + the lane's suites).
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\r47f\lane_check_r47.ps1 <a|m|f|lead> [--phases=hall,cloister,fall] [--dmg=3] [--walk_max=60] [--no-walk] [--no-clip] [--no-suites]
param([Parameter(Mandatory = $true, Position = 0)][string]$Lane, [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest)
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not $env:CALAMITY_RUN_DIR) { $env:CALAMITY_RUN_DIR = 'r47' }
if (-not $env:CALAMITY_GODOT_SLOT) { $env:CALAMITY_GODOT_SLOT = 'Local\CalamityGodotR47' + $Lane.ToUpper() }
Push-Location $root
try { python (Join-Path $root 'tools\r47f\lane_check_r47.py') $Lane @Rest; exit $LASTEXITCODE } finally { Pop-Location }
