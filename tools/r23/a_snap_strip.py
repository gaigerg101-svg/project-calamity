"""Run 23 lane A (item 1): one before/after strip of the three snaps (hard landing, pogo landing, air dash), every tick, from the moves audit's
logs (tools/r22/a_moves_audit.tscn; the BEFORE rows draw land_hard from the kept original strip). 2x, a row per (move, before/after).
  python tools/r23/a_snap_strip.py <audits dir> <out.png>
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r21"))
import e_strip  # noqa: E402

ORIG = "assets/wip/hero_pixellab/r23/inbetween/orig/land_hard.png"
MOVES = [("hard landing", "base", "land_hard", -3, 12), ("pogo landing", "extra", "jump_land", -4, 10), ("air dash", "base", "dash_air", -3, 8)]


def first_tick(rows, anim, seg_hint):
    for i, r in enumerate(rows):
        if r["anim"] == anim and r["seg"] == seg_hint and rows[i - 1]["anim"] != anim:
            return i
    return None


def main():
    d, out = Path(sys.argv[1]), sys.argv[2]
    S = 2
    lines = []
    for name, which, anim, pre, n in MOVES:
        seg = {"land_hard": "hard_land", "jump_land": "down_air", "dash_air": "dash_air"}[anim]
        for tag in ("before", "after"):
            rows = json.load(open(d / f"audit_{tag}_{which}.json", encoding="utf-8"))["rows"]
            k = first_tick(rows, anim, seg)
            tiles = []
            for i in range(k + pre, k + pre + n):
                r = json.loads(json.dumps(rows[i]))
                if tag == "before":
                    for L in r.get("lay", []):
                        if L["p"].endswith("hero_pl/land_hard.png"):
                            L["p"] = "res://" + ORIG
                tiles.append(e_strip.tile(r))
            lines.append((f"{name} {tag} (ticks {k + pre}..{k + pre + n - 1})", tiles))
    tw, th = tiles[0].shape[1], tiles[0].shape[0]
    W = max(len(t) for _, t in lines) * (tw * S + 2) + 4
    img = Image.new("RGB", (W, len(lines) * (th * S + 16) + 4), (12, 12, 16))
    dr = ImageDraw.Draw(img)
    for li, (label, tiles) in enumerate(lines):
        y = 4 + li * (th * S + 16)
        dr.text((4, y), label, fill=(230, 230, 230))
        for k, t in enumerate(tiles):
            img.paste(Image.fromarray(t).convert("RGB").resize((tw * S, th * S), Image.NEAREST), (4 + k * (tw * S + 2), y + 14))
    img.save(out)
    print(out, img.size)


if __name__ == "__main__":
    main()
