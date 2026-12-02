#!/usr/bin/env bash
# Run 52 lane R: the OFF proof. 12 precision fights (--jump=1, seeds 1-12) in a v3-r51-final tree (git archive of addons art assets audio data game rooms tools + root files,
# imported, this branch's precision_bot.gd copied in) and in this branch with F2 SNOW BOSS > R52 RIMEFANG OFF (its default): every field of every fight line must match.
#   bash tools/r52r/off_proof.sh <old tree> old|new
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OLD="$1"
WHICH="$2"
OUT="$ROOT/proofs/r52/r"
mkdir -p "$OUT"
export CALAMITY_RUN_DIR=r52 'CALAMITY_GODOT_SLOT=Local\CalamityGodotR52R'
ARGS="--jump=1 --bot=precision --fights=12 --seed=1 --max_s=240"
if [ "$WHICH" = "old" ]; then
  CALAMITY_USER_TAG=calamity-demo-3-r52r-off python "$ROOT/tools/godot_slot.py" --timeout 580 -- --headless --fixed-fps 60 --path "$OLD" res://tools/r46f/r46f_fight.tscn -- $ARGS > "$OUT/off_proof_old.log" 2>&1
  grep "R46F FIGHT" "$OUT/off_proof_old.log" > "$OUT/off_proof_old_f.txt"
  echo "old $(wc -l < "$OUT/off_proof_old_f.txt") fights"
else
  CALAMITY_USER_TAG=calamity-demo-3-r52r python "$ROOT/tools/godot_slot.py" --timeout 580 -- --headless --fixed-fps 60 --path "$ROOT" res://tools/r46f/r46f_fight.tscn -- $ARGS --f2.r52_rimefang=off > "$OUT/off_proof_new.log" 2>&1
  grep "R46F FIGHT" "$OUT/off_proof_new.log" > "$OUT/off_proof_new_f.txt"
  echo "new $(wc -l < "$OUT/off_proof_new_f.txt") fights; $(grep -m1 'R46F ROWS' "$OUT/off_proof_new.log")"
  if diff -q "$OUT/off_proof_old_f.txt" "$OUT/off_proof_new_f.txt" > /dev/null; then echo "OFF PROOF: IDENTICAL"; else echo "OFF PROOF: DIFFERENT"; fi
fi
