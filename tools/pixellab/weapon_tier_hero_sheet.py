#!/usr/bin/env python3
"""Run 09 A4: the weapon tier looks ON THE HERO at tiers 1 / 4 / 6 / 8, colour and greyscale (lead, 9 Nov).
  sword: sword_hit1 contact drawing + the sword layer at its hand key;  bow: bow_draw full drawing + bow + nocked arrow;
  magic: magic_cast_r release drawing + the bolt at the hand tip (the bolt recoloured by the tier).
Same rules as the game: weapon_tier.gdshader (exact recolour + 1 px rim outside the silhouette) and WeaponSparks (tier 6: 3 sparks, tier 8: 5,
a 3 px plus on a weapon edge pixel, drift <= 8 px). Measures: off-palette px, rim px outside the 1 px band (0 by construction, counted),
spark distance from the weapon, greyscale mean difference between tiers.

    python -I tools/pixellab/weapon_tier_hero_sheet.py
"""
from __future__ import annotations

import json
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
from weapon_tier_sheet import LOOKS, cell, font, hexrgb, palette_set, tier_look, weapons  # noqa: E402

HP = ROOT / "assets" / "approved" / "hero_pl"
OUT = ROOT / "assets" / "wip" / "ranger_r9" / "tiers"
K = 3
BG = (46, 33, 77, 255)


def strip_cell(clip: str, i: int) -> tuple[np.ndarray, dict]:
    meta = json.loads((ROOT / "data" / "anim" / "hero_pl" / f"{clip}.json").read_text(encoding="utf-8"))
    w, h = meta["cell"]
    a = np.array(Image.open(HP / f"{clip}.png").convert("RGBA"))
    return a[:h, i * w:(i + 1) * w].copy(), meta


def paste(canvas: np.ndarray, top: np.ndarray, x: int, y: int, behind: bool = False) -> None:
    for yy, xx in zip(*np.nonzero(top[..., 3] == 255)):
        X, Y = x + xx, y + yy
        if 0 <= X < canvas.shape[1] and 0 <= Y < canvas.shape[0] and (not behind or canvas[Y, X, 3] == 0):
            canvas[Y, X] = top[yy, xx]


def sparks(canvas: np.ndarray, weapon_mask: np.ndarray, weapon: str, tier: int, seed: int) -> float:
    """Draw tier sparks on edge pixels of the weapon (behind the body: only on empty pixels). Returns the largest distance from the weapon."""
    row = LOOKS[weapon]["tiers"][str(tier)]
    if not row["particle"]:
        return 0.0
    c0 = hexrgb(row["to"][-1]); c1 = hexrgb(row["glow"] or row.get("spark2") or row["to"][-1])
    m = weapon_mask
    edge = m & ~(np.roll(m, 1, 0) & np.roll(m, -1, 0) & np.roll(m, 1, 1) & np.roll(m, -1, 1))
    ys, xs = np.nonzero(edge)
    rnd = random.Random(seed)
    n = 5 if tier >= 8 else 3
    worst = 0.0
    for k in range(n):
        j = rnd.randrange(len(xs))
        age = rnd.randrange(0, 14)
        dx, dy = rnd.uniform(-0.4, 0.4) * age, rnd.uniform(-0.6, -0.2) * age
        d = (dx * dx + dy * dy) ** 0.5
        if d > 8.0:
            dx, dy = dx * 8.0 / d, dy * 8.0 / d
        px, py = int(round(xs[j] + dx)), int(round(ys[j] + dy))
        worst = max(worst, float(np.min(np.hypot(xs - px, ys - py))))
        pts = [(px, py, c0)] + ([(px + 1, py, c1), (px - 1, py, c1), (px, py + 1, c1), (px, py - 1, c1)] if age < 5 else [])
        for (x, y, c) in pts:
            if 0 <= x < canvas.shape[1] and 0 <= y < canvas.shape[0] and canvas[y, x, 3] == 0:
                canvas[y, x] = (*c, 255)
    return worst


def scene(weapon: str, tier: int) -> tuple[np.ndarray, dict]:
    ws = weapons()
    pad = 24
    if weapon == "ferrum":
        body, meta = strip_cell("sword_hit1", 3)
        key = meta["sword"][3]
        k = round(float(key["angle"]) / 11.25) % 32
        w = cell(HP / "sword" / "sword_t1.png", k)
        hx, hy, g = key["x"], key["y"], 48
    elif weapon == "sagitta":
        body, meta = strip_cell("bow_draw", 2)
        key = meta["bow"][2]
        w = cell(HP / "bow" / f"bow_{key['state']}.png", key["angle_k"])
        arr = cell(HP / "bow" / "arrow.png", key["angle_k"])
        import math
        a = math.radians(key["angle_k"] * 11.25)
        nx, ny = round(-key["draw"] * math.cos(a)), round(-key["draw"] * math.sin(a))
        paste(w, arr, nx, ny)
        hx, hy, g = key["x"], key["y"], 48
    else:
        body, meta = strip_cell("magic_cast_r", 2)
        tip = meta["tips"][2]
        w = ws["arcanum"]
        hx, hy, g = tip[0] + 30, tip[1], 48
    H, W = body.shape[0] + 2 * pad, body.shape[1] + 2 * pad + 40
    canvas = np.zeros((H, W, 4), np.uint8)
    wl, rim = tier_look(w, weapon, tier)
    layer = np.zeros_like(canvas)
    paste(layer, wl, pad + hx - g, pad + hy - g)
    wmask = layer[..., 3] == 255
    paste(canvas, body, pad, pad)
    front = weapon != "arcanum" or True
    paste(canvas, layer, 0, 0, behind=not front)
    if weapon == "sagitta":  # the fist over the grip
        fist = [tuple(p) for p in []]
    drift = sparks(canvas, wmask, weapon, tier, seed=tier * 31 + len(weapon))
    return canvas, {"rim_px": rim, "spark_max_px_from_weapon": round(drift, 1)}


def up(a: np.ndarray) -> Image.Image:
    bg = Image.new("RGBA", (a.shape[1], a.shape[0]), BG)
    bg.alpha_composite(Image.fromarray(a, "RGBA"))
    return bg.resize((a.shape[1] * K, a.shape[0] * K), Image.NEAREST)


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    pal = palette_set()
    f = font()
    rep: dict = {}
    rows: list[list[tuple[str, Image.Image]]] = []
    for weapon in ("ferrum", "sagitta", "arcanum"):
        col, grey = [], []
        gl = []
        for t in (1, 4, 6, 8):
            a, m = scene(weapon, t)
            op = a[..., 3] == 255
            m["off_palette"] = int(sum(1 for c in map(tuple, a[op][:, :3]) if c not in pal))
            rep[f"{weapon}_t{t}"] = m
            im = up(a)
            col.append((f"{weapon} t{t}", im))
            g = im.convert("L")
            gl.append(np.array(g, dtype=int))
            grey.append((f"{weapon} t{t} grey", g.convert("RGBA")))
        diffs = {}
        ts = (1, 4, 6, 8)
        for i in range(4):
            for j in range(i + 1, 4):
                diffs[f"{ts[i]}-{ts[j]}"] = round(float(np.abs(gl[i] - gl[j]).mean()), 2)
        rep[f"{weapon}_grey_mean_diff"] = diffs
        rows.append(col)
        rows.append(grey)
    W = max(sum(im.width + 10 for _, im in r) for r in rows) + 10
    H = sum(max(im.height for _, im in r) + 30 for r in rows) + 10
    sh = Image.new("RGBA", (W, H), (18, 16, 26, 255))
    d = ImageDraw.Draw(sh)
    y = 10
    for r in rows:
        x = 10
        for lab, im in r:
            sh.paste(im, (x, y))
            d.text((x + 4, y + 4), lab, fill=(255, 230, 140, 255), font=f)
            x += im.width + 10
        y += max(im.height for _, im in r) + 30
    sh.save(OUT / "tiers_on_hero.png")
    (OUT / "tiers_on_hero.json").write_text(json.dumps(rep, indent=1), encoding="utf-8")
    print(json.dumps(rep, indent=1))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
