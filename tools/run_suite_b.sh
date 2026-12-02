#!/bin/bash
# lane B helper: one gdUnit suite through the lane B Godot slot with a hard timeout. usage: tools/run_suite_b.sh b4_polish_test [timeout_s]
SUITE=$1
T=${2:-420}
cd /c/Users/gaige/calamity-demo-3
mkdir -p logs/lane_b
CALAMITY_GODOT_SLOT='Local\CalamityGodotLaneB' timeout $((T+60)) python tools/godot_slot.py --timeout $T -- --headless --path . -s -d --remote-debug tcp://127.0.0.1:1 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests/$SUITE.gd --ignoreHeadlessMode -c > logs/lane_b/$SUITE.log 2>&1
echo "exit $?"
sed 's/\x1b\[[0-9;]*m//g' logs/lane_b/$SUITE.log | grep -E "Statistics|FAILED|SCRIPT ERROR|Parse Error" | tail -12
