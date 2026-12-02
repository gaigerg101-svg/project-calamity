<#
  init.ps1 - one command: import the project, run the checks, open the movement lab.
  Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File init.ps1 [-NoCheck] [-Editor] [-Combat]
    -NoCheck  skip tools\check.ps1 (just import and play)
    -Editor   open the Godot editor instead of running the lab
    -Combat   open the combat lab (dummies, turret, the four weapon types) instead of the movement lab
    -Lab      open the movement lab even when UI > R59 TITLE is ON (Run 59: with that row ON every launch opens the title)
    -Test     TEST MODE for this run (F1 / F2 / cheats; nothing saved)
#>
param([switch]$NoCheck, [switch]$Editor, [switch]$Combat, [switch]$Lab, [switch]$Test)

$root = $PSScriptRoot
$godot = if ($env:GODOT_BIN) { $env:GODOT_BIN } else { 'C:\Godot\Godot.exe' }
Set-Location $root

Write-Host 'Importing...'
# through the one Godot lane (tools\godot_slot.py: one process at a time, hard 10-minute kill) so a stuck import can never hang this script
& python (Join-Path $root 'tools\godot_slot.py') --exe $godot --timeout 600 -- --headless --path $root --import | Out-Null

if (-not $NoCheck) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'tools\check.ps1') -Fast
    if ($LASTEXITCODE -ne 0) { Write-Host 'Checks failed (see above). Opening anyway.' }
}

if ($Editor) {
    Start-Process -FilePath $godot -ArgumentList @('--path', $root, '--editor')
} else {
    Write-Host 'Keys: WASD/arrows move, Space jump, L/Shift dash, J attack (slot A), K attack (slot B), E grapple, F parry, Q interact, S+J pogo in the air.'
    Write-Host 'Lab keys: F1 tuning, F2 lab menu (relics, weapons, tier), F3 movement preset (movement lab), G awakened, 1-4 weapon in slot A, F9 record a tape.'
    $scene = if ($Combat) { 'res://rooms/combat/combat_lab.tscn' } else { 'res://rooms/test/movement_lab.tscn' }
    # R59F begin
    # Run 59 F (N16): with UI > R59 TITLE ON the game opens on its title (THE LAB is an entry there). The row's value is read READ-ONLY from
    # the saved settings (never written here), else the code's default; OFF: the lab as before.
    $cfg = Join-Path $env:APPDATA 'Godot\app_userdata\Project Calamity (Demo 3)\f2_tunables.cfg'
    $hit = if (Test-Path $cfg) { Select-String -Path $cfg -Pattern '^r59_title\s*=\s*(true|false)' | Select-Object -First 1 } else { $null }
    if (-not $hit) { $hit = Select-String -Path (Join-Path $root 'game\ui\menus\f2_tunables.gd') -Pattern 'const R59_TITLE_DEFAULT: bool = (true|false)' | Select-Object -First 1 }
    if (-not $Combat -and -not $Lab -and $hit -and $hit.Matches[0].Groups[1].Value -eq 'true') { $scene = 'res://rooms/showcase/title.tscn' }
    $launch = @('--path', $root, $scene)
    if ($Test) { $launch += @('--', '--f2.loadout_test_mode=on') }
    Start-Process -FilePath $godot -ArgumentList $launch
    # R59F end
}
