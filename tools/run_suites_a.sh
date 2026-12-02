#!/bin/bash
# lane A helper: several gdUnit suites in a row through the lane A slot, one summary line each. usage: tools/run_suites_a.sh suite1 suite2 ...
cd /c/Users/gaige/calamity-demo-3
for s in "$@"; do
  /c/Users/gaige/calamity-demo-3/tools/run_suite_a.sh $s 500 > /dev/null 2>&1
  line=$(sed 's/\x1b\[[0-9;]*m//g' logs/lane_a/$s.log | grep -E "^Statistics" | tail -1)
  echo "$s: $line"
done
