"""Run 29 lane F: before/after 12 fps strips of the pass's sheets beside the hero (the pick page's cell: the Forest floor, the hero at 1x),
for the effects that are not the Sapheart's (those are captured in the game: tools/r29/f_sap_strips.py). Before = the sheet the game
spawned in Run 28 (R29 PIXELFX OFF) or nothing; after = the r29f sheet. Each sheet's pivot sits on the event's anchor.
Writes proofs/r29/fx/<name>/{before,after}_NN.png (1x) and proofs/r29/fx/<name>/sheet.png (3x, before row over after row).

  python tools/r29/f_fx_strips.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "fx_pick"))
import compose  # noqa: E402

OUT = ROOT / "proofs" / "r29" / "fx"
FOREST_BG = ROOT / "proofs" / "r28" / "frames" / "o_shots_g" / "forest_left.png"
SCALE = 3
# name, before id (or ""), after id, anchor (dx, dy from the hero's feet), hero clip, drawing, target dummy?
STRIPS = [
    ("dash_dust", "dash_kick", "r29f_dash_dust", (0, 0), "dash", 2, False),
    ("dash_wind", "dash_wind", "r29f_dash_wind", (0, -24), "dash", 2, False),
    ("parried_pod_ricochet", "", "r29f_ricochet", (16, -30), "parry_ferrum", 3, False),
    ("mawroot_bite", "", "r29f_maw_bite", (60, -14), "idle", 0, False),
    ("logroller_log_lands", "", "r29f_log_land", (70, 0), "idle", 0, False),
    ("husk_burst", "", "r29f_husk_burst", (70, 0), "idle", 0, False),
    ("forest_enemy_death", "", "r29f_bark_death", (60, 0), "idle", 0, False),
    ("forest_leaf", "", "r29f_leaf", (30, -60), "idle", 0, False),
]


def catalog() -> dict:
    cat: dict = {}
    for f in sorted((ROOT / "data").glob("fx_catalog*.json")):
        cat.update(json.loads(f.read_text(encoding="utf-8")))
    return cat


def frames_of(e: dict) -> list[Image.Image]:
    sheet = Image.open(ROOT / e["sheet"].replace("res://", "")).convert("RGBA")
    fw, fh = e["size"]
    angles = e.get("row_order", e["angles"])
    row = angles.index(0) if 0 in angles else 0
    n = int(e["frames"])
    fps = int(e["fps"])
    out = []
    for k in range(int(n / fps * 12) + 1):
        i = min(n - 1, int(k * fps / 12))
        out.append(sheet.crop((i * fw, row * fh, i * fw + fw, row * fh + fh)))
    return out


def cell_bg() -> Image.Image:
    im = Image.open(FOREST_BG).convert("RGBA")
    return im.crop((224, 248, 224 + compose.CW, 248 + compose.CH))


def main() -> int:
    cat = catalog()
    bg = cell_bg()
    for name, before, after, (dx, dy), clip, drawing, target in STRIPS:
        hero = compose.hero_layer(clip, drawing)
        if target:
            t = compose.target_layer()
            t.alpha_composite(hero)
            hero = t
        d = OUT / name
        d.mkdir(parents=True, exist_ok=True)
        rows = []
        for side, gid in (("before", before), ("after", after)):
            fr = frames_of(cat[gid]) if gid else [Image.new("RGBA", (1, 1))]
            px, py = cat[gid]["pivot"] if gid else (0, 0)
            if gid and target:
                # a hit layer: HitFxCap.anchor centres the biggest frame's drawing on the contact point (as the game does)
                big = max(fr, key=lambda f: (f.getbbox() or (0, 0, 0, 0))[2] * (f.getbbox() or (0, 0, 0, 0))[3])
                bb = big.getbbox() or (0, 0, big.width, big.height)
                px, py = (bb[0] + bb[2]) // 2, (bb[1] + bb[3]) // 2
            cells = []
            for i, f in enumerate(fr):
                c = bg.copy()
                c.alpha_composite(hero)
                if gid:
                    layer = Image.new("RGBA", c.size)
                    layer.paste(f, (compose.HX + dx - px, compose.HY + dy - py), f)
                    c.alpha_composite(layer)
                c.save(d / f"{side}_{i:02d}.png")
                cells.append(c)
            rows.append((side, gid or "(nothing: Run 28 drew no effect here, or code bits)", cells))
        n = max(len(r[2]) for r in rows)
        cols = min(n, 10)
        lines = (n + cols - 1) // cols
        W = Image.new("RGBA", (cols * compose.CW, 2 * lines * compose.CH + 28), (12, 10, 18, 255))
        dr = ImageDraw.Draw(W)
        for ri, (side, gid, cells) in enumerate(rows):
            y0 = ri * (lines * compose.CH + 14)
            dr.text((2, y0 + 1), f"{side.upper()}: {gid}", fill=(230, 220, 200, 255))
            for i, c in enumerate(cells):
                W.paste(c, ((i % cols) * compose.CW, y0 + 14 + (i // cols) * compose.CH))
        W.resize((W.width * SCALE, W.height * SCALE), Image.NEAREST).save(d / "sheet.png")
        print(name, "before", len(rows[0][2]), "after", len(rows[1][2]))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
