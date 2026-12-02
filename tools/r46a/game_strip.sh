#!/bin/sh
# Run 46 lane A: a windowed in-game capture of F's fight (F2 R46 NEW FIGHT pinned ON by the runner, lane R's arena), the clips as the
# player sees them; a still every 4 ticks; then a 1x contact sheet. Capped at 5 minutes of wall time (Run 19). Usage: sh game_strip.sh <tag> [seed]
TAG=${1:-a}; SEED=${2:-3}
cd /c/Users/gaige/calamity-demo-3-r46a || exit 1
export CALAMITY_RUN_DIR=r46 CALAMITY_GODOT_SLOT='Local\CalamityGodotR46A'
rm -rf proofs/r46/a/game_$TAG
timeout 300 python tools/godot_slot.py --timeout 290 -- --fixed-fps 60 --path . res://tools/r46f/r46f_fight.tscn -- --bot=precision --fights=1 --max_s=12 --seed=$SEED --shots=proofs/r46/a/game_$TAG --every=4 2>&1 | grep -E "R46F (FIGHT|SUMMARY)|SCRIPT ERROR" | cut -c1-300
# the viewport image is linear HDR: convert every still to sRGB (what the screen shows), as the still tools do (ColliderDump.to_srgb8),
# unless F's runner already does it (it does since F head 5): converting twice washes the frames out
grep -q to_srgb8 tools/r46f/r46f_fight.gd || python - "$TAG" <<'PY'
import glob, sys, numpy as np
from PIL import Image
lut = np.clip(np.round(np.array([(12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055) for c in np.arange(256) / 255.0]) * 255), 0, 255).astype(np.uint8)
for f in glob.glob(f"proofs/r46/a/game_{sys.argv[1]}/*.png"):
    Image.fromarray(lut[np.array(Image.open(f).convert("RGB"))]).save(f)
PY
ls proofs/r46/a/game_$TAG | wc -l
