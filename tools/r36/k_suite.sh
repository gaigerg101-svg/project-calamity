#!/bin/bash
# Run gdUnit suites one by one through godot_slot, print the Statistics line + failing lines. usage: k_suite.sh suite1 suite2 ...
for s in "$@"; do
  out=$(python tools/godot_slot.py --timeout 400 -- --headless --path . -s -d --remote-debug tcp://127.0.0.1:1 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests/$s.gd --ignoreHeadlessMode -c 2>&1 | sed 's/\x1b\[[0-9;]*m//g')
  echo "== $s: $(echo "$out" | grep -E '^Statistics' | tail -1)"
  echo "$out" | grep -E "FAILED$|FAILED [0-9]" | head -6
done
