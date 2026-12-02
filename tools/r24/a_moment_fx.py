#!/usr/bin/env python3
"""Run 24 lane A (item 1): the weapon moment's column, drawn from the picked effect of data/fx_picks.json row 12 (level-up / unlock:
pickups/loot-beam, assets/ui/fx/ichor_unlock.png), the same source and recipe as the level-up beam (tools/r22/b_level_fx.py), RECOLOURED
offline to ONE weapon's own ramp (never gold): the grapple's steel, Arcanum's violet, Sagitta's teal. No new drawing: every pixel is the
picked effect's, mapped through a ramp; alpha stays 0 / 255 (ordered dither). 24 frames at 20 fps (1.2 s); rises out of the ground in 4
frames, thins out in the last 4.
  python tools/r24/a_moment_fx.py    -> assets/hero_fx/r24/moment_<key>.png + .json
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets" / "ui" / "fx" / "ichor_unlock.png"
OUT_DIR = ROOT / "assets" / "hero_fx" / "r24"
W, H, N_SRC, N = 56, 158, 48, 24
SRC_RAMP = [(138, 68, 16), (224, 138, 20), (255, 201, 52), (255, 240, 138), (248, 242, 224)]
RAMPS = {  # dark -> lightest, then white: each weapon's own ramp (art/palette.json; the grapple rope's steel, data/fx_picks.json r21c rows)
    "grapple": ["#4a4166", "#766c98", "#b5b4d0", "#dcdcec", "#ffffff"],
    "arcanum": ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#ffffff"],
    "sagitta": ["#0c3f4c", "#14808a", "#2ed0be", "#9af5dc", "#ffffff"],
}
RAMP_AT = [0, 1, 2, 3, 3]  # the source's 5 tones -> the ramp (the cream core lands on the pale tint, never white-gold)
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def rgb(h: str) -> tuple[int, int, int]:
    return int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)


def build(key: str) -> Path:
    ramp = RAMPS[key]
    src = Image.open(SRC).convert("RGBA")
    out = Image.new("RGBA", (W * N, H), (0, 0, 0, 0))
    for i in range(N):
        fr = src.crop((i * 2 * W, 0, i * 2 * W + W, H)).load()
        dst = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = dst.load()
        for y in range(H):
            for x in range(W):
                r, g, b, a = fr[x, y]
                if a == 0:
                    continue
                if i < 4:
                    edge = H * (1.0 - (i + 1) / 4.0)
                    if y < edge or (y < edge + 4 and BAYER[y % 4][x % 4] < (y - edge) * 4):
                        continue
                if i >= N - 4:
                    keep = (N - 1 - i) / 4.0
                    if BAYER[y % 4][x % 4] >= keep * 16:
                        continue
                idx = min(range(5), key=lambda k: sum((SRC_RAMP[k][c] - (r, g, b)[c]) ** 2 for c in range(3)))
                d[x, y] = rgb(ramp[RAMP_AT[idx]]) + (255,)
        out.alpha_composite(dst, (i * W, 0))
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    path = OUT_DIR / f"moment_{key}.png"
    out.save(path)
    frames = [{"filename": f"moment_{key} {i}", "frame": {"x": i * W, "y": 0, "w": W, "h": H}, "rotated": False, "trimmed": False,
               "spriteSourceSize": {"x": 0, "y": 0, "w": W, "h": H}, "sourceSize": {"w": W, "h": H}, "duration": 50} for i in range(N)]
    path.with_suffix(".json").write_text(json.dumps({"frames": frames, "meta": {"image": path.name, "size": {"w": W * N, "h": H},
        "note": f"Run 24 A: data/fx_picks.json row 12 (pickups/loot-beam) in the {key} ramp; tools/r24/a_moment_fx.py"}}, indent=1) + "\n",
        encoding="utf-8")
    return path


def main() -> int:
    for k in RAMPS:
        p = build(k)
        im = Image.open(p).convert("RGBA")
        gold = sum(1 for px in im.getdata() if px[3] and px[0] > 180 and px[1] > 120 and px[2] < 90)
        print("wrote", p, im.size, "gold px", gold)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
