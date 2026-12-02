#!/bin/bash
# Run 38 P0 helper (kept for Run 40): run gdUnit suites IN ORDER in one Godot process (finds suites that leak state).
# usage: bash tools/r40/run_suites.sh <outname> <timeout_s> suite1 suite2 ...   (suite = file name without .gd); logs in proofs/r40/suites/
SP=/c/Users/gaige/calamity-demo-3/proofs/r40/suites; mkdir -p $SP
OUT=$1; TO=$2; shift 2
ARGS=()
for s in "$@"; do ARGS+=(-a "res://tests/$s.gd"); done
export CALAMITY_RUN_DIR=r40
export CALAMITY_GODOT_SLOT='Local\CalamityGodotR40L2'
python /c/Users/gaige/calamity-demo-3/tools/godot_slot.py --timeout $TO -- --headless --path C:/Users/gaige/calamity-demo-3 -s -d --remote-debug tcp://127.0.0.1:1 res://addons/gdUnit4/bin/GdUnitCmdTool.gd "${ARGS[@]}" --ignoreHeadlessMode -c > $SP/$OUT.raw 2>&1
echo "exit $?" 
sed -r 's/\x1b\[[0-9;]*[A-Za-z]//g' $SP/$OUT.raw > $SP/$OUT.log
grep -E "^Statistics:|Overall Summary|Executed test suites| FAILED" $SP/$OUT.log | head -60
echo "SCRIPT ERRORs: $(grep -c 'SCRIPT ERROR' $SP/$OUT.log)"
