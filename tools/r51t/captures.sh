#!/usr/bin/env bash
# Run 51 lane T: the per-tick in-game captures for a head (windowed, --fixed-fps 60, one shot a tick), each with the row ON and OFF.
#   bash tools/r51t/captures.sh <name> <phase> <max_s> <move,move,...>
# Writes proofs/r51/t/cap_<name>_{on,off}/ (PNG a tick) and proofs/r51/t/cap_<name>_{on,off}.txt (the probe's lines).
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export CALAMITY_RUN_DIR=r51 CALAMITY_USER_TAG=calamity-demo-3-r51t 'CALAMITY_GODOT_SLOT=Local\CalamityGodotR51T'
name="$1"; ph="$2"; secs="$3"; moves="$4"
for m in on off; do
  rm -rf "$ROOT/proofs/r51/t/cap_${name}_${m}"
  python "$ROOT/tools/godot_slot.py" --timeout 280 -- --fixed-fps 60 --path "$ROOT" res://tools/r51t/string_probe.tscn -- --arena=49 --bot=none --fights=1 --seed=1 \
    --max_s="$secs" --boss_pct=60 --force_phase="$ph" --f2.r51_strings=$m --force_string="$moves" --shots="proofs/r51/t/cap_${name}_${m}" --every=1 \
    --probe_out="res://proofs/r51/t/cap_${name}_${m}.jsonl" > "$ROOT/proofs/r51/t/cap_${name}_${m}.txt" 2>&1
  echo "$name $m exit=$? shots=$(ls "$ROOT/proofs/r51/t/cap_${name}_${m}" 2>/dev/null | wc -l) $(grep -c 'SCRIPT ERROR' "$ROOT/proofs/r51/t/cap_${name}_${m}.txt") script errors"
  grep "R51T FORCE" "$ROOT/proofs/r51/t/cap_${name}_${m}.txt" | head -6
done
