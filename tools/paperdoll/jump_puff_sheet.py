"""Run 09 B5: the lead's pick sheet for the two air-jump accessories' puffs. Each candidate (pixelfx, rendered by the recipes cand_jq_* /
cand_js_* in tools/pixelfx/calamity-recipes-r9b.json into assets/wip/fx/) is drawn behind the hero's double-jump take-off drawing at game
scale, its pivot at his feet, on four of its frames; once at 1x (true size) and once at 3x.
    python tools/paperdoll/jump_puff_sheet.py  -> proofs/r9/b5/jump_puffs_pick.png
"""
from __future__ import annotations

import json
import os

from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
WIP = os.path.join(ROOT, "assets", "wip", "fx")
OUT = os.path.join(ROOT, "proofs", "r9", "b5", "jump_puffs_pick.png")
ROWS = [("Gale Quill A: calamity/dash-wind (steel)", "cand_jq_a"), ("Gale Quill B: calamity/world_feather (steel)", "cand_jq_b"),
        ("Gale Quill C: calamity/dust-puff (steel)", "cand_jq_c"), ("Skystep Anklet A: calamity/sigil-burst reach 14 (sagitta)", "cand_js_a"),
        ("Skystep Anklet B: calamity/fizzle-puff (sagitta)", "cand_js_b"), ("Skystep Anklet C: calamity/hit-spark (sagitta)", "cand_js_c")]
BG = (40, 44, 60, 255)


def main() -> int:
    info = json.load(open(os.path.join(ROOT, "data", "anim", "hero_pl", "double_jump.json"), encoding="utf-8-sig"))
    cw, ch = info["cell"]
    ax, ay = info["anchor"]
    hero = Image.open(os.path.join(ROOT, "assets", "approved", "hero_pl", "double_jump.png")).convert("RGBA").crop((0, 0, cw, ch))
    tiles = []
    for name, key in ROWS:
        meta = json.load(open(os.path.join(WIP, key, key + ".json"), encoding="utf-8"))["meta"]["pixelfx"]
        fw, fh = meta["frameSize"]
        px, py = meta["pivot"]
        sheet = Image.open(os.path.join(WIP, key, key + ".png")).convert("RGBA")
        n = meta["frames"]
        picks = sorted({0, n // 4, n // 2, (3 * n) // 4})
        frames = []
        for f in picks:
            fx = sheet.crop((f * fw, 0, (f + 1) * fw, fh))
            W, H = max(cw, fw) + 40, ch + fh
            can = Image.new("RGBA", (W, H), BG)
            ox, oy = W // 2 - ax, 10
            # the puff behind him, its pivot on his feet (facing right)
            can.alpha_composite(fx, (ox + ax - px, oy + ay - py))
            can.alpha_composite(hero, (ox, oy))
            frames.append(can.crop(can.getbbox()) if can.getbbox() else can)
        tiles.append((name, frames))
    th = max(f.size[1] for _, fs in tiles for f in fs)
    W1 = max(sum(f.size[0] + 4 for f in fs) for _, fs in tiles)
    out = Image.new("RGBA", (W1 * 4 + 40, len(tiles) * (th * 3 + 20) + 24), (24, 24, 30, 255))
    dr = ImageDraw.Draw(out)
    dr.text((4, 4), "air-jump puffs: 3 candidates per accessory behind the double-jump drawing, pivot at his feet; left 1x (game scale), right 3x", fill=(230, 230, 230, 255))
    y = 24
    for name, frames in tiles:
        dr.text((4, y), name, fill=(230, 230, 230, 255))
        y += 14
        x = 4
        for f in frames:
            out.paste(f, (x, y + th - f.size[1]))
            x += f.size[0] + 4
        x = W1 + 20
        for f in frames:
            out.paste(f.resize((f.size[0] * 3, f.size[1] * 3), Image.NEAREST), (x, y + (th - f.size[1]) * 3))
            x += f.size[0] * 3 + 8
        y += th * 3 + 6
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    out.save(OUT)
    print(OUT, out.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
