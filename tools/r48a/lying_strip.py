"""Run 48 lane A: the lying breath's 1x strips from tools/r48a/lying_capture.tscn frames (ON beside OFF).

  python tools/r48a/lying_strip.py [--dir=proofs/r48/a/lying] [--every=2] [--box=250,190,520,292]

Writes <dir>/lying_strip_1x.png (OFF = Run 47's 4-drawing ping-pong above, ON = the 7-drawing loop below; one cell every `every` ticks of the choice
shot, 1x, a tick label over each cell) and prints the per-tick changed-pixel share inside the box for both (how much moves from tick to tick).
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]


def frames(d: Path) -> list[Image.Image]:
    return [Image.open(p).convert("RGBA") for p in sorted(d.glob("c_*.png"))]


def main(argv: list[str]) -> int:
    o = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    d = ROOT / o.get("dir", "proofs/r48/a/lying")
    every = int(o.get("every", "2"))
    box = tuple(int(v) for v in o.get("box", "285,186,455,280").split(","))
    bw, bh = box[2] - box[0], box[3] - box[1]
    groups = [("OFF = Run 47 in game: 4 drawings x 11 ticks", frames(d / "cap_off"))]
    if (d / "cap_r47").is_dir():
        groups.append(("Run 47's unwired 7-drawing loop (desire_lying_r47)", frames(d / "cap_r47")))
    groups.append(("ON = R48: 7 drawings x 6/5 ticks (desire_lying_r48)", frames(d / "cap_on")))
    n = min(len(g[1]) for g in groups)
    idx = list(range(0, n, every))
    cols = 11
    rows = (len(idx) + cols - 1) // cols
    lab = 10
    gh = rows * (bh + lab) + 16
    sheet = Image.new("RGBA", (cols * (bw + 2), len(groups) * gh), (16, 16, 24, 255))
    dr = ImageDraw.Draw(sheet)
    for gi, (name, fr) in enumerate(groups):
        y0 = gi * gh
        dr.text((2, y0 + 2), name, fill=(240, 240, 250, 255))
        for k, t in enumerate(idx):
            x = (k % cols) * (bw + 2)
            y = y0 + 16 + (k // cols) * (bh + lab)
            dr.text((x + 2, y), f"t{t}", fill=(170, 170, 190, 255))
            sheet.paste(fr[t].crop(box), (x, y + lab))
        ch = []
        for t in range(1, n):
            a = np.array(fr[t - 1].crop(box))[..., :3].astype(int)
            b = np.array(fr[t].crop(box))[..., :3].astype(int)
            ch.append(float((np.abs(a - b).sum(axis=2) > 24).mean()))
        moving = [c for c in ch if c > 0.0005]
        print(f"{name}: ticks {n}, ticks with a change {len(moving)}, mean change on those {np.mean(moving) if moving else 0:.4f}, max {max(ch):.4f}")
    out = d / "lying_strip_1x.png"
    sheet.save(out)
    print("wrote", out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
