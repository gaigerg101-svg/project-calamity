"""Run 16 lane D: the eye trail's contact sheets from tools/r16d/eye_stills.tscn's frames.

  python tools/r16d/eye_sheet.py [--tag pass1]

Crops 112x88 round him out of every 640x360 frame (1x, as GG sees it) and lays them out at 3x, one row per room and act, stamped with the commit.
Writes proofs/r16/d/eye/sheet_<room>[_<tag>].png.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "proofs" / "r16" / "d" / "eye" / "raw"
OUT = ROOT / "proofs" / "r16" / "d" / "eye"
CW, CH, SC = 112, 88, 3


def main() -> int:
    tag = ""
    if "--tag" in sys.argv:
        tag = "_" + sys.argv[sys.argv.index("--tag") + 1]
    global RAW, OUT
    if "--dir" in sys.argv:  # another capture folder with the same raw/index.json (tools/r16d/steer_strip.tscn)
        OUT = ROOT / sys.argv[sys.argv.index("--dir") + 1]
        RAW = OUT / "raw"
    head = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    index = json.loads((RAW / "index.json").read_text(encoding="utf-8"))
    rooms: dict = {}
    for r in index:
        rooms.setdefault(r["room"], {}).setdefault(r["act"], []).append(r)
    for room, acts in rooms.items():
        cols = max(len(v) for v in acts.values())
        sheet = Image.new("RGB", (cols * CW * SC + 90, len(acts) * CH * SC + 14), (20, 18, 28))
        d = ImageDraw.Draw(sheet)
        for row, (act, shots) in enumerate(acts.items()):
            d.text((2, row * CH * SC + 4), act, fill=(255, 255, 255))
            d.text((2, row * CH * SC + 18), "len %.0f px" % shots[-1]["len"], fill=(200, 200, 200))
            for k, s in enumerate(shots):
                im = Image.open(RAW / s["file"]).convert("RGB")
                x0 = int(round(s["x"])) - CW // 2
                y0 = int(round(s["y"])) - CH + 20
                x0 = min(max(x0, 0), im.size[0] - CW)
                y0 = min(max(y0, 0), im.size[1] - CH)
                c = im.crop((x0, y0, x0 + CW, y0 + CH)).resize((CW * SC, CH * SC), Image.NEAREST)
                sheet.paste(c, (90 + k * CW * SC, row * CH * SC))
        d.text((2, sheet.size[1] - 12), "eye trail, %s, commit %s%s, 3x" % (room, head, tag), fill=(255, 230, 120))
        sheet.save(OUT / ("sheet_%s%s.png" % (room, tag)))
        print(OUT / ("sheet_%s%s.png" % (room, tag)), sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
