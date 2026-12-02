#!/usr/bin/env python3
"""Run 59 Y: the check-d stills (neutral names) put back in lesson order with a label, two per sheet (640x720) and one 1x sheet of all.

  python tools/r59y/order_stills.py <readers_dir> <out_dir> [--tag=before]
"""
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw

def main() -> int:
    src = Path(sys.argv[1]); out = Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
    tag = "before"
    for a in sys.argv[3:]:
        if a.startswith("--tag="):
            tag = a.split("=", 1)[1]
    key = json.loads((src / "key_r58t.json").read_text())
    rows = []
    for grid, lab in key.items():
        n, rid = lab.split(" ", 1)
        rows.append((int(n), rid, src / grid))
    rows.sort()
    ims = []
    for n, rid, p in rows:
        im = Image.open(p).convert("RGB")
        d = ImageDraw.Draw(im)
        d.rectangle([0, 0, 150, 11], fill=(0, 0, 0))
        d.text((2, 0), f"{n:02d} {rid} {tag}", fill=(255, 255, 255))
        im.save(out / f"{tag}_{n:02d}_{rid}.png")
        ims.append(im)
    for i in range(0, len(ims), 2):
        pair = ims[i:i + 2]
        sh = Image.new("RGB", (640, 360 * len(pair)))
        for j, im in enumerate(pair):
            sh.paste(im, (0, 360 * j))
        sh.save(out / f"{tag}_pair_{i // 2:02d}.png")
    print("rooms", len(ims), "->", out)
    return 0

if __name__ == "__main__":
    sys.exit(main())
