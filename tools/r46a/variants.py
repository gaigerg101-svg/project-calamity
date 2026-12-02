"""Run 46 lane A: the tell variants of the R46 clips (Run 45's recolour: only the hot crack pixels move along a ramp; crimson = a danger
tell, GOLD = the parry strike only). Writes <clip>_red / <clip>_gold .png + a copy of the clip JSON (same frames, holds, events, sockets).
  python tools/r46a/variants.py rake1:red,gold roll:red,gold pounce:red
"""
import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r45b"))
import recolour_clip as RC  # noqa: E402

DIR = ROOT / "assets/bosses/rimefang_r46"
for spec in sys.argv[1:]:
    clip, tags = spec.split(":")
    a = np.array(Image.open(DIR / f"{clip}.png").convert("RGBA"))
    for tag in tags.split(","):
        img = RC.recolour(a, RC.RAMPS[tag])
        Image.fromarray(img).save(DIR / f"{clip}_{tag}.png")
        # snap the ramp to art/palette.json (Run 45's ramp carries 3 off-palette colours; the meter counts them as pops)
        import subprocess
        subprocess.run([sys.executable, str(ROOT / "tools/r46a/snap_palette.py"), str(DIR / f"{clip}_{tag}.png")], check=True, capture_output=True)
        shutil.copy(DIR / f"{clip}.json", DIR / f"{clip}_{tag}.json")
        m = RC.crack_mask(a)
        print(clip, tag, "crack px", int(m.sum()))
