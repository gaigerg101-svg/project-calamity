#!/bin/bash
# lane A helper: one gdUnit suite through the lane A Godot slot with a hard timeout. usage: tools/run_suite_a.sh a4_weapons_test [timeout_s]
SUITE=$1
T=${2:-420}
cd /c/Users/gaige/calamity-demo-3
mkdir -p logs/lane_a
CALAMITY_GODOT_SLOT='Local\CalamityGodotLaneA' timeout $((T+60)) python tools/godot_slot.py --timeout $T -- --headless --path . -s -d --remote-debug tcp://127.0.0.1:1 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests/$SUITE.gd --ignoreHeadlessMode -c > logs/lane_a/$SUITE.log 2>&1
echo "exit $?"
grep -E "Statistics|Executed|FAILED|PASSED|Error|ERROR|failed" logs/lane_a/$SUITE.log | tail -30
