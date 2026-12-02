"""Run 16 lane D: a 12 fps strip's sheets from a raw folder of 640x360 frames (tools/r16d/awaken_strip.tscn and friends).

  python tools/r16d/strip_sheet.py proofs/r16/d/awaken [--tag pass1] [--cols 4] [--rows 4]

Writes <dir>/strip_<n>[_<tag>].png: the whole frames at 1x in a grid (cols x rows a sheet), each labelled with its tick and stage; and
<dir>/eye_3x[_<tag>].png: a 112x72 crop round his eye of every frame at 3x. Stamped with the commit.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def arg(name: str, default: str) -> str:
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def main() -> int:
    d = ROOT / sys.argv[1]
    raw = d / "raw"
    tag = arg("--tag", "")
    tag = "_" + tag if tag else ""
    cols, rows = int(arg("--cols", "4")), int(arg("--rows", "4"))
    head = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    idx = json.loads((raw / "index.json").read_text(encoding="utf-8"))
    frames = idx["frames"] if isinstance(idx, dict) else idx
    per = cols * rows
    for n in range(0, len(frames), per):
        part = frames[n:n + per]
        sheet = Image.new("RGB", (cols * 640, rows * 360 + 12), (20, 18, 28))
        dr = ImageDraw.Draw(sheet)
        for k, f in enumerate(part):
            im = Image.open(raw / f["file"]).convert("RGB")
            x, y = (k % cols) * 640, (k // cols) * 360
            sheet.paste(im, (x, y))
            dr.text((x + 4, y + 2), "t %d  %s  %s" % (f["tick"], f.get("stage", ""), f.get("beat", "")), fill=(255, 230, 120))
        dr.text((2, sheet.size[1] - 11), "%s, commit %s%s, 12 fps (every 5th tick), 1x" % (sys.argv[1], head, tag), fill=(255, 230, 120))
        sheet.save(d / ("strip_%d%s.png" % (n // per + 1, tag)))
        print(d / ("strip_%d%s.png" % (n // per + 1, tag)), sheet.size)
    cw, ch, sc, ec = 112, 72, 3, 6
    er = (len(frames) + ec - 1) // ec
    eye = Image.new("RGB", (ec * cw * sc, er * ch * sc + 12), (20, 18, 28))
    dr = ImageDraw.Draw(eye)
    for k, f in enumerate(frames):
        im = Image.open(raw / f["file"]).convert("RGB")
        x0 = min(max(int(round(f["ex"])) - cw // 2, 0), 640 - cw)
        y0 = min(max(int(round(f["ey"])) - ch // 2, 0), 360 - ch)
        c = im.crop((x0, y0, x0 + cw, y0 + ch)).resize((cw * sc, ch * sc), Image.NEAREST)
        x, y = (k % ec) * cw * sc, (k // ec) * ch * sc
        eye.paste(c, (x, y))
        dr.text((x + 3, y + 2), "t %d" % f["tick"], fill=(255, 230, 120))
    dr.text((2, eye.size[1] - 11), "%s, his eye, commit %s%s, 3x" % (sys.argv[1], head, tag), fill=(255, 230, 120))
    eye.save(d / ("eye_3x%s.png" % tag))
    print(d / ("eye_3x%s.png" % tag), eye.size)
    if frames and "bx" in frames[0]:  # session 4: his whole body (the coat is behind his head; the eye crop cut it off), each tile with its drawing
        cw, ch, sc = 160, 96, 2
        body = Image.new("RGB", (ec * cw * sc, er * ch * sc + 12), (20, 18, 28))
        dr = ImageDraw.Draw(body)
        for k, f in enumerate(frames):
            im = Image.open(raw / f["file"]).convert("RGB")
            x0 = min(max(int(round(f["bx"])) - cw // 2, 0), 640 - cw)
            y0 = min(max(int(round(f["by"])) - ch // 2, 0), 360 - ch)
            c = im.crop((x0, y0, x0 + cw, y0 + ch)).resize((cw * sc, ch * sc), Image.NEAREST)
            x, y = (k % ec) * cw * sc, (k // ec) * ch * sc
            body.paste(c, (x, y))
            dr.text((x + 3, y + 2), "t %d  %s #%d" % (f["tick"], f.get("anim", ""), f.get("frame", -1)), fill=(255, 230, 120))
        dr.text((2, body.size[1] - 11), "%s, his body, commit %s%s, 2x" % (sys.argv[1], head, tag), fill=(255, 230, 120))
        body.save(d / ("body_2x%s.png" % tag))
        print(d / ("body_2x%s.png" % tag), body.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
