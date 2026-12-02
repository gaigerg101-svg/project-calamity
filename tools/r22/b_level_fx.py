#!/usr/bin/env python3
"""Run 22 lane B: the level-up beam, drawn from the picked effect of data/fx_picks.json row 12 (level-up / unlock: pickups/loot-beam, the
sheet assets/ui/fx/ichor_unlock.png) RECOLOURED offline to the hero's opal eye colours: silver-white, cyan, violet, rose (never gold).
No new drawing: every pixel is the picked effect's, mapped through a ramp; alpha stays 0 / 255 (the dither is ordered).
  * 24 frames (every 2nd of the 48), each hue holds 6 frames; at a change the core of the column takes the new hue one frame before its edges
    (the eye's rule: the change steps from the centre out, never a blend);
  * the column rises out of the ground in 4 frames (a dithered wipe from the bottom) and thins out by ordered dither in the last 4.
  python tools/r22/b_level_fx.py         -> assets/ui/fx/level_up.png + level_up.json
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets" / "ui" / "fx" / "ichor_unlock.png"
OUT = ROOT / "assets" / "ui" / "fx" / "level_up.png"
W, H, N_SRC, N = 56, 158, 48, 24
SRC_RAMP = [(138, 68, 16), (224, 138, 20), (255, 201, 52), (255, 240, 138), (248, 242, 224)]
HUES = [  # silver-white, cyan, violet, rose: dark -> lightest, then white (the eye's own colours; steel / sagitta / arcanum ramps + the eye's rose)
    ["#766c98", "#b5b4d0", "#dcdcec", "#f8f2e0", "#ffffff"],
    ["#14808a", "#2ed0be", "#9af5dc", "#e8fff8", "#ffffff"],
    ["#5b47c9", "#8f80f0", "#d0c8ff", "#f4f0ff", "#ffffff"],
    ["#a8688a", "#ffb8d4", "#ffd6e6", "#fff0f6", "#ffffff"],
]
RAMP_AT = [0, 1, 1, 2, 3]  # the source's 5 tones -> the hue's ramp: the body (the two light golds) lands on its tinted mid, the cream on its pale
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def rgb(h: str) -> tuple[int, int, int]:
    return int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)


def hue_of(i: int, x: int) -> int:
    k = i // 6
    if i % 6 == 0 and k > 0 and abs(x - W // 2) > 7:  # the first frame of a change: only the core has turned
        return k - 1
    return k


def main() -> int:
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
                if i < 4:  # rises out of the ground: a wipe from the bottom with a 4 px ordered-dither edge
                    edge = H * (1.0 - (i + 1) / 4.0)
                    if y < edge or (y < edge + 4 and BAYER[y % 4][x % 4] < (y - edge) * 4):
                        continue
                if i >= N - 4:  # thins out by ordered dither
                    keep = (N - 1 - i) / 4.0
                    if BAYER[y % 4][x % 4] >= keep * 16:
                        continue
                idx = min(range(5), key=lambda k: sum((SRC_RAMP[k][c] - (r, g, b)[c]) ** 2 for c in range(3)))
                d[x, y] = rgb(HUES[hue_of(i, x)][RAMP_AT[idx]]) + (255,)
        out.alpha_composite(dst, (i * W, 0))
    out.save(OUT)
    frames = [{"filename": f"level_up {i}", "frame": {"x": i * W, "y": 0, "w": W, "h": H}, "rotated": False, "trimmed": False,
               "spriteSourceSize": {"x": 0, "y": 0, "w": W, "h": H}, "sourceSize": {"w": W, "h": H}, "duration": 50} for i in range(N)]
    (OUT.with_suffix(".json")).write_text(json.dumps({"frames": frames, "meta": {"image": "level_up.png", "size": {"w": W * N, "h": H},
        "note": "Run 22 B: data/fx_picks.json row 12 (pickups/loot-beam) in the opal eye colours; tools/r22/b_level_fx.py"}}, indent=1) + "\n", encoding="utf-8")
    print("wrote", OUT, out.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
