#!/usr/bin/env python3
"""Run 53 lane V: one painted band from one or two PixelLab panels (--panel_b=) (create_image_pro, style = our own kept art, never a mock-up), made wide enough for its
parallax by mirroring: A | flip(A) | A | ... (a mirror join is continuous at the seam column, so no seam is drawn; flip_h only, nothing scaled).
  python tools/r53v/mirror_band.py <panel.png> <out.png> --pattern=AfA [--crop=x,y,w,h] [--grade=r,g,b] [--piece=pl53_x] [--why="..."]
--crop cuts the panel first (whole pixels); --grade multiplies each channel (a level match to the room, applied per texel, a fixed map); alpha is
forced to 0/255. The band is listed in art/kit/provenance.json (art_checks provenance) with its piece name and this script."""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def main() -> None:
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    args = dict(a.split("=", 1) for a in sys.argv[3:] if "=" in a)
    a = np.asarray(Image.open(src).convert("RGBA")).copy()
    if "--crop" in args:
        x, y, w, h = (int(v) for v in args["--crop"].split(","))
        a = a[y:y + h, x:x + w]
    if "--grade" in args:
        g = np.array([float(v) for v in args["--grade"].split(",")], dtype=np.float32)
        a[..., :3] = np.clip(a[..., :3].astype(np.float32) * g, 0, 255).astype(np.uint8)
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0).astype(np.uint8)
    b = a
    if "--panel_b" in args:  # a second panel: B / b (flipped) in the pattern
        b = np.asarray(Image.open(args["--panel_b"]).convert("RGBA")).copy()
        if "--grade" in args:
            b[..., :3] = np.clip(b[..., :3].astype(np.float32) * g, 0, 255).astype(np.uint8)
        b[..., 3] = np.where(b[..., 3] >= 128, 255, 0).astype(np.uint8)
    pick = {"A": a, "f": a[:, ::-1], "B": b, "b": b[:, ::-1]}
    parts = [pick[c] for c in args.get("--pattern", "AfA")]
    band = np.concatenate(parts, axis=1)
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(band, "RGBA").save(out)
    rel = out.resolve().relative_to(ROOT).as_posix()
    pf = ROOT / "art/kit/provenance.json"
    prov = json.loads(pf.read_text(encoding="utf-8"))
    prov[rel] = {"mockup": None, "pieces": [args.get("--piece", "pl53_" + out.stem)],
                 "script": "tools/r53v/mirror_band.py %s (one create_image_pro panel, style = our kept Snow art; %s)" % (args.get("--pattern", "AfA"), args.get("--why", ""))}
    pf.write_text(json.dumps(prov, indent=1, ensure_ascii=False), encoding="utf-8", newline="\n")  # the file's own format (indent 1, no final newline)
    print(rel, band.shape[1], "x", band.shape[0])


if __name__ == "__main__":
    main()
