#!/usr/bin/env bash
# Run 25 lane C (C2): render the three takes (v 0..2) of tools/pixelfx/src/fx/calamity/en25-<enemy>.js as pixelfx contact sheets, stacked in
# proofs/r25/c/scratch/fx/<enemy>_3.png (the draft / look step of the pixelfx loop).   bash tools/r25/c_fx_draft.sh <enemy> [--all]
set -e
E=$1; shift || true
ROOT=C:/Users/gaige/calamity-demo-3-r25c
S=$ROOT/proofs/r25/c/scratch/fx
for v in 0 1 2; do node $ROOT/tools/pixelfx/tools/render.mjs calamity/en25-$E --opts "{\"v\":$v}" --out $S/${E}_v$v "$@" >/dev/null; done
python -c "
from PIL import Image
ims=[Image.open('$S/${E}_v%d/calamity/en25-$E/contact.png' % v) for v in range(3)]
W=max(i.width for i in ims); sh=Image.new('RGB',(W,sum(i.height for i in ims)))
y=0
for i in ims: sh.paste(i,(0,y)); y+=i.height
sh.save('$S/${E}_3.png'); print('$S/${E}_3.png', sh.size)"
