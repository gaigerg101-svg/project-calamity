#!/usr/bin/env python3
"""Run 59 Y: per room, the three after-stills side by side (1920 x 360) and that row UNDER the lead's converted before-sheet
(C:/Users/gaige/calamity-demo-3/proofs/r59/before/srgb/NN_<id>_1x.png): <out>/cmp_NN_<id>.png (1920 x 724). sRGB both.
  python tools/r59y/sheets.py proofs/r59/y/after3 proofs/r59/y/sheets3
"""
import sys, glob, re
from pathlib import Path
from PIL import Image, ImageDraw
src, out = Path(sys.argv[1]), Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
BEFORE = Path("C:/Users/gaige/calamity-demo-3/proofs/r59/before/srgb")
rooms = sorted({re.sub(r"_t\d+\.png$", "", Path(p).name) for p in glob.glob(str(src / "*_t030.png"))})
for r in rooms:
    row = Image.new("RGB", (1920, 360))
    for i, t in enumerate(("t030", "t090", "t150")):
        p = src / f"{r}_{t}.png"
        if p.exists():
            row.paste(Image.open(p).convert("RGB"), (640 * i, 0))
    row.save(out / f"{r}_after_1x.png")
    b = BEFORE / f"{r}_1x.png"
    if not b.exists():  # T's 11-room table renumbers the rooms: the before-sheet of the same room id
        rid = r.split("_", 1)[1] if "_" in r else r
        hits = sorted(BEFORE.glob(f"[0-9][0-9]_{rid}_1x.png"))
        if hits:
            b = hits[0]
    sh = Image.new("RGB", (1920, 724), (0, 0, 0))
    if b.exists():
        sh.paste(Image.open(b).convert("RGB").crop((0, 0, 1920, 360)), (0, 0))
    sh.paste(row, (0, 364))
    d = ImageDraw.Draw(sh)
    for y, tag in ((0, "BEFORE (today, sRGB)"), (364, "AFTER (R59 TUTORIAL PASS ON)")):
        d.rectangle([1700, y, 1919, y + 11], fill=(0, 0, 0)); d.text((1702, y), f"{r} {tag}", fill=(255, 255, 255))
    sh.save(out / f"cmp_{r}.png")
print(len(rooms), "rooms ->", out)
