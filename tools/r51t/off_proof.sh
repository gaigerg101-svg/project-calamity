#!/usr/bin/env bash
# Run 51 lane T: the OFF proof. 12 precision fights (--jump=1, seeds 1-12) in a v3-r50-final tree and in this branch with every R51 row pinned OFF
# (the R51 rows default ON since main 88bc1cd65); every field of every fight line must match.
#   bash tools/r51t/off_proof.sh <v3-r50-final tree (git archive minus proofs/docs/_to_delete, imported, this branch's precision_bot.gd copied in)>
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OLD="$1"
OUT="$ROOT/proofs/r51/t"
export CALAMITY_RUN_DIR=r51 'CALAMITY_GODOT_SLOT=Local\CalamityGodotR51T'
ARGS="--jump=1 --bot=precision --fights=12 --seed=1 --max_s=240"
CALAMITY_USER_TAG=calamity-demo-3-r51t-off python "$OLD/tools/godot_slot.py" --timeout 570 -- --headless --fixed-fps 60 --path "$OLD" res://tools/r46f/r46f_fight.tscn -- $ARGS > "$OUT/off_proof_old.log" 2>&1
CALAMITY_USER_TAG=calamity-demo-3-r51t python "$ROOT/tools/godot_slot.py" --timeout 570 -- --headless --fixed-fps 60 --path "$ROOT" res://tools/r46f/r46f_fight.tscn -- $ARGS \
  --f2.r51_strings=off --f2.r51_fixes=off --f2.r51_transitions=off > "$OUT/off_proof_new.log" 2>&1
grep "R46F FIGHT" "$OUT/off_proof_old.log" > "$OUT/off_proof_old_f.txt"
grep "R46F FIGHT" "$OUT/off_proof_new.log" > "$OUT/off_proof_new_f.txt"
echo "old $(wc -l < "$OUT/off_proof_old_f.txt") fights, new $(wc -l < "$OUT/off_proof_new_f.txt") fights; $(grep -m1 'R46F ROWS' "$OUT/off_proof_new.log")"
if diff -q "$OUT/off_proof_old_f.txt" "$OUT/off_proof_new_f.txt" > /dev/null; then echo "OFF PROOF: IDENTICAL"; else echo "OFF PROOF: DIFFERENT"; fi
