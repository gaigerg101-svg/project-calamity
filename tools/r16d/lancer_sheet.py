"""Run 16 lane D, session 4: the Thrall Lancer's 12 fps strip as sheets, from tools/r16d/lancer_strip.tscn's frames.

  python tools/r16d/lancer_sheet.py [--tag pass1]

A 208x80 crop round the Lancer and the hero out of every 640x360 frame at 3x, 4 a row, each with its tick, state, clip and drawing.
Writes proofs/r16/d/lancer/sheet_<pass>_3x[_<tag>].png. Stamped with the commit.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "proofs" / "r16" / "d" / "lancer"
CW, CH, SC, COLS = 208, 80, 3, 3


def main() -> int:
    tag = "_" + sys.argv[sys.argv.index("--tag") + 1] if "--tag" in sys.argv else ""
    head = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    idx = json.loads((D / "raw" / "index.json").read_text(encoding="utf-8"))
    passes: dict = {}
    for f in idx["frames"]:
        passes.setdefault(f["pass"], []).append(f)
    for name, frames in passes.items():
        rows = (len(frames) + COLS - 1) // COLS
        sheet = Image.new("RGB", (COLS * CW * SC, rows * CH * SC + 14), (20, 18, 28))
        dr = ImageDraw.Draw(sheet)
        for k, f in enumerate(frames):
            im = Image.open(D / "raw" / f["file"]).convert("RGB")
            mid = (f["hx"] + f["ex"]) / 2.0
            x0 = min(max(int(round(mid)) - CW // 2, 0), 640 - CW)
            y0 = min(max(int(round(f["ey"])) - CH + 12, 0), 360 - CH)
            c = im.crop((x0, y0, x0 + CW, y0 + CH)).resize((CW * SC, CH * SC), Image.NEAREST)
            x, y = (k % COLS) * CW * SC, (k // COLS) * CH * SC
            sheet.paste(c, (x, y))
            dr.text((x + 3, y + 2), "t %d  %s %d  %s #%d  hp %d" % (f["tick"], f["state"], f["state_f"], f["clip"], f["frame"], f["hero_hp"]), fill=(255, 230, 120))
        dr.text((2, sheet.size[1] - 12), "the Thrall Lancer, pass %s, 12 fps (every 5th tick), 3x, commit %s%s  %s" % (name, head, tag, json.dumps(idx["result"].get(name, {}))), fill=(255, 230, 120))
        out = D / ("sheet_%s_3x%s.png" % (name, tag))
        sheet.save(out)
        print(out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
