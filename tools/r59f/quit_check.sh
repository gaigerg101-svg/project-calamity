#!/bin/sh
# Run 59 F item 0: a player's QUIT exits clean? Each case: the exit code + any new Godot event 1000 in the Windows Application log.
# Usage (from the worktree): sh tools/r59f/quit_check.sh   (windowed runs, about 20 s each, one at a time through godot_slot)
cd "$(dirname "$0")/../.." || exit 1
export CALAMITY_RUN_DIR=${CALAMITY_RUN_DIR:-r59} CALAMITY_USER_TAG=${CALAMITY_USER_TAG:-calamity-demo-3-r59f}
export CALAMITY_GODOT_SLOT=${CALAMITY_GODOT_SLOT:-'Local\CalamityGodotR59F'}
run_case() {
  t0=$(date '+%Y-%m-%dT%H:%M:%S')
  python tools/godot_slot.py --timeout 90 -- --path . res://tools/r59f/quit_probe.tscn -- --scene="$1" --how="$2" > "proofs/r59/f/quit_$3.log" 2>&1
  code=$?
  sleep 3
  n=$(powershell -NoProfile -Command "(Get-WinEvent -FilterHashtable @{LogName='Application'; Id=1000; StartTime=[datetime]'$t0'} -ErrorAction SilentlyContinue | Where-Object { \$_.Message -match 'Godot' }).Count")
  echo "QUIT $3: exit $code, new Godot crash events: $n, $(grep -m1 'R59F QUIT' proofs/r59/f/quit_$3.log)"
}
mkdir -p proofs/r59/f
run_case res://rooms/test/movement_lab.tscn pause lab_esc
run_case res://rooms/story/street.tscn pause street_esc
run_case res://rooms/showcase/title.tscn tree title_quit
run_case res://rooms/showcase/title.tscn close title_x
