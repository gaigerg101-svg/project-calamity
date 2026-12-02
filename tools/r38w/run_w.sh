#!/bin/bash
# Run 39 W: run gdUnit suites in the r39w worktree. usage: bash tools/r38w/run_w.sh <outname> <timeout_s> suite1 suite2 ...
W=C:/Users/gaige/calamity-demo-3-r39w
OUT=$1; TO=$2; shift 2
ARGS=()
for s in "$@"; do ARGS+=(-a "res://tests/$s.gd"); done
mkdir -p $W/proofs/r39/w
export CALAMITY_RUN_DIR=r39
export CALAMITY_GODOT_SLOT='Local\CalamityGodotR39W'
python $W/tools/godot_slot.py --timeout $TO -- --headless --path $W -s -d --remote-debug tcp://127.0.0.1:1 res://addons/gdUnit4/bin/GdUnitCmdTool.gd "${ARGS[@]}" --ignoreHeadlessMode -c > $W/proofs/r39/w/$OUT.raw 2>&1
echo "exit $?"
sed -r 's/\x1b\[[0-9;]*[A-Za-z]//g' $W/proofs/r39/w/$OUT.raw > $W/proofs/r39/w/$OUT.log
grep -E "^Statistics:|Overall Summary|Executed test suites| FAILED|Failed|failure" $W/proofs/r39/w/$OUT.log | head -60
echo "SCRIPT ERRORs: $(grep -c 'SCRIPT ERROR' $W/proofs/r39/w/$OUT.log)"
