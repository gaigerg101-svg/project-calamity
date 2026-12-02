#!/usr/bin/env bash
# Run 61 lane S (N10's close, item 5): the mix per area at the SHIPPED flags (mute_all TRUE, music_off FALSE in memory), SOUND > R61 SFX OFF then ON,
# the same beat, the same walk, real damage. Movie Maker renders (silent on the speakers), lane M's table (tools/r60m/render_seam.py).
#   bash tools/r61s/mix_areas.sh [secs]      -> proofs/r61/s/mix/<area>_<off|on>/mix.json + the table lines in proofs/r61/s/mix/summary.txt
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SECS="${1:-75}"
export CALAMITY_RUN_DIR=r61 'CALAMITY_GODOT_SLOT=Local\CalamityGodotR61FS'
OUT="$ROOT/proofs/r61/s/mix"
mkdir -p "$OUT"
: > "$OUT/summary.txt"
for area in forest_edge snow_s1 wasteland_w1; do
  for row in off on; do
    export CALAMITY_USER_TAG="calamity-demo-3-r61s-mix-$area-$row"
    timeout 600 python "$ROOT/tools/r60m/render_seam.py" --start="$area" --secs="$SECS" --name="${area}_$row" --dmg=1 --flags=ship \
      --f2.r61_sfx="$row" --f2.r61_songs=on --f2.r61_no_choice=on --out="$OUT/${area}_$row" --timeout=420 > "$OUT/${area}_$row.txt" 2>&1
    { echo "== $area R61 SFX $row"; grep -E "mix integrated|music under the effects|power ratio" "$OUT/${area}_$row.txt"; } >> "$OUT/summary.txt"
    rm -f "$OUT/${area}_$row/clip.mp4"
  done
done
cat "$OUT/summary.txt"
