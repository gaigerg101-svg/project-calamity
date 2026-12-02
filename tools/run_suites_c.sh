#!/bin/bash
# lane C helper (Run 10): gdUnit suites one after another through the Godot slot, one summary line each, full log in logs/lane_c/<suite>.log.
# usage: bash tools/run_suites_c.sh r10c_beam_test a4_weapons_test ...
cd "$(dirname "$0")/.."
for s in "$@"; do
  python tools/godot_slot.py --timeout 500 -- --headless --path . -s -d --remote-debug tcp://127.0.0.1:1 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests/$s.gd --ignoreHeadlessMode -c > logs/lane_c/$s.log 2>&1
  line=$(sed 's/\x1b\[[0-9;]*m//g' logs/lane_c/$s.log | grep -E "^Statistics|Overall Summary|Run tests ends" | tail -1)
  fails=$(sed 's/\x1b\[[0-9;]*m//g' logs/lane_c/$s.log | grep -cE "FAILED|ERROR" )
  echo "$s: $line (FAILED/ERROR lines: $fails)"
done
