#!/bin/bash
# Run 52 lane E: the sweep of the suites listed in proofs/r52/e/sweep_suites.txt (batches of 12, results appended to proofs/r52/e/sweep_h12.txt)
cd /c/Users/gaige/calamity-demo-3-r52e
export CALAMITY_RUN_DIR=r52 CALAMITY_USER_TAG=calamity-demo-3-r52e CALAMITY_GODOT_SLOT='Local\CalamityGodotR52E'
mapfile -t S < <(tr -d '\r' < proofs/r52/e/sweep_suites.txt)
: > proofs/r52/e/sweep_h12.txt
i=0
while [ $i -lt ${#S[@]} ]; do
  batch=("${S[@]:$i:12}")
  python tools/r47f/run_suite.py "${batch[@]}" --timeout=500 >> proofs/r52/e/sweep_h12.txt 2>&1
  echo "batch $i done $(date +%H:%M): $(grep -c 'suite .*: PASS' proofs/r52/e/sweep_h12.txt) PASS, $(grep -c 'suite .*: FAIL' proofs/r52/e/sweep_h12.txt) FAIL"
  i=$((i+12))
done
echo SWEEP DONE
