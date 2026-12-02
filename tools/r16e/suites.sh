#!/usr/bin/env bash
# Run 16 lane E: run gdUnit suites one after another through the lane's Godot slot; one line per failure and one summary line per suite.
#   bash tools/r16e/suites.sh r16_e_fall_move_test r13a_fall_test ...
export CALAMITY_GODOT_SLOT='Local\CalamityGodotR16E'
cd "$(dirname "$0")/../.." || exit 1
for t in "$@"; do
  echo "== $t"
  python tools/godot_slot.py --timeout 500 -- --headless --path . -s -d --remote-debug tcp://127.0.0.1:1 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a "res://tests/$t.gd" --ignoreHeadlessMode -c 2>&1 \
    | sed 's/\x1b\[[0-9;]*m//g' | grep -E "FAILED|Statistics|SCRIPT ERROR" -A2 | grep -v "STARTED\|^--\|Overall\|^$" | head -40
done
