#!/bin/bash
# one or more gdUnit suites in ANY worktree through a named Godot slot with a hard timeout.
# usage: tools/run_suite_at.sh <worktree_dir> <slot_name> <timeout_s> suite1 [suite2 ...]
#   e.g. tools/run_suite_at.sh ../calamity-demo-3-r5a 'Local\CalamityGodotLaneA' 500 r5_a1_test
WT=$(cd "$1" && pwd); SLOT=$2; T=$3; shift 3
mkdir -p "$WT/logs/suites"
for SUITE in "$@"; do
  CALAMITY_GODOT_SLOT="$SLOT" timeout $((T+60)) python "$WT/tools/godot_slot.py" --timeout $T -- --headless --path "$WT" -s -d --remote-debug tcp://127.0.0.1:1 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests/$SUITE.gd --ignoreHeadlessMode -c > "$WT/logs/suites/$SUITE.log" 2>&1
  code=$?
  line=$(sed 's/\x1b\[[0-9;]*m//g' "$WT/logs/suites/$SUITE.log" | grep -E "^Statistics|Overall Summary" | tail -1)
  echo "$SUITE: exit $code $line"
  sed 's/\x1b\[[0-9;]*m//g' "$WT/logs/suites/$SUITE.log" | grep -E "FAILED|SCRIPT ERROR|Parse Error" | head -8
done
