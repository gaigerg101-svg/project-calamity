# Run 63 W (W4): K's fighting meter (tools/r38/e_wl_room.tscn: dodges, real damage, sword, K's combat row ON) on each of the three sealed arenas (WORLD > R63 WASTELAND).
# Prints the arena's close / open line (seconds, kills) and the room's hits / deaths. Silent (Dummy audio, headless). One Godot at a time through godot_slot.
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\r63w\gauntlet_fight.ps1
$env:CALAMITY_RUN_DIR = 'r63'
if (-not $env:CALAMITY_USER_TAG) { $env:CALAMITY_USER_TAG = 'calamity-demo-3-r63w' }
if (-not $env:CALAMITY_GODOT_SLOT) { $env:CALAMITY_GODOT_SLOT = 'Local\CalamityGodotR63WA' }
Set-Location (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
$spots = @(@('picket', 1900, 258, 1900, 2500), @('lorry', 4230, 318, 4230, 4850), @('valve', 14420, 318, 14420, 15100))
foreach ($s in $spots) {
  $id = $s[0]
  "== $id $(Get-Date -Format HH:mm:ss)"
  python tools/godot_slot.py --timeout 240 -- --headless --fixed-fps 60 --disable-vsync --audio-driver Dummy --path . res://tools/r38/e_wl_room.tscn -- --scene=res://rooms/wasteland/place44.tscn --rooms=res://data/wasteland/rooms44.json --retry=1 --runs=1 --secs=200 --x=$($s[1]) --y=$($s[2]) --xlo=$($s[3]) --xhi=$($s[4]) --weapon=ferrum --f2.r63_combat=on --f2.r63_wasteland=on 2>&1 | Select-String "R63K|R44E ROOM |R39E ROOM |R63W|SCRIPT ERROR" | Select-Object -First 30 | ForEach-Object { $_.Line.Substring(0, [Math]::Min(200, $_.Line.Length)) }
}
"done $(Get-Date -Format HH:mm:ss)"
