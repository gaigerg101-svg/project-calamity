#!/usr/bin/env bash
# Run 21 lead: one bot balance batch to completion (each balance.py call runs <= 270 s of jobs and skips jobs already done).
#   bash tools/r21/lead_batch.sh <phase> <first_seed> <seeds> <out.jsonl>
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export CALAMITY_GODOT_SLOT='Local\CalamityGodotR21Lead'
want=$(( $3 * 3 ))
for i in $(seq 1 12); do
  n=$( [ -f "$ROOT/$4" ] && grep -c . "$ROOT/$4" || echo 0 )
  [ "$n" -ge "$want" ] && break
  python "$ROOT/tools/r19/balance.py" --phase "$1" --first-seed "$2" --seeds "$3" --out "$4" > /dev/null 2>&1
done
python "$ROOT/tools/r19/balance.py" --report "$4"
