#!/usr/bin/env python3
"""Run 15 lane C: a 3x strip per Desire animation (its drawings in order, ticks under each) from assets/bosses/desire_r15/, for the look-at-every-frame
check.  python tools/r15/desire_anim_sheet.py <anim> [<anim> ...]  -> proofs/r15/c_desire/anim_<name>_3x.png (stamped with the commit)."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "assets" / "bosses" / "desire_r15"


def main() -> int:
    h = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    m = json.loads((D / "desire.json").read_text())
    sheet = Image.open(D / "desire.png").convert("RGBA")
    cw, ch = m["cell"]
    for name in sys.argv[1:]:
        t2f = m["animations"][name]["tick_to_frame"]
        runs: list[list[int]] = []
        for f in t2f:
            if runs and runs[-1][0] == f:
                runs[-1][1] += 1
            else:
                runs.append([f, 1])
        out = Image.new("RGBA", (len(runs) * cw * 3, ch * 3 + 16), (26, 21, 38, 255))
        d = ImageDraw.Draw(out)
        for i, (f, n) in enumerate(runs):
            fr = m["frames"][f]["frame"]
            c = sheet.crop((fr["x"], fr["y"], fr["x"] + cw, fr["y"] + ch)).resize((cw * 3, ch * 3), Image.NEAREST)
            out.alpha_composite(c, (i * cw * 3, 0))
            d.text((i * cw * 3 + 4, ch * 3 + 2), f"{m['frame_names'][f]} x{n}", fill=(255, 201, 52))
        d.text((out.width - 260, ch * 3 + 2), f"{h}  {name}", fill=(181, 180, 208))
        out.convert("RGB").save(ROOT / "proofs" / "r15" / "c_desire" / f"anim_{name}_3x.png")
        print(name, [(m["frame_names"][f], n) for f, n in runs])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
