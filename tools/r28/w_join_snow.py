"""Run 28 lane W (leftover 3): a second greybox join proof, the Forest into the Snow pass (areas.md 5): the trees thin (the front strip is
sparse thin trunks and wind-bent firs, not a wall), the grade cools by camera x, the snow starts light and thickens (WeatherSnow keys).
Dusk-blue snow, never white (lit snow luma <= ~127, no snow pixel above 150: the hero stays the brightest).

  python tools/r28/w_join_snow.py

Writes art/arenas/forest/snow_fg.png (the thinning front strip), art/arenas/forest/n0_play.png (the Snow screen: a dusk-blue sky, the
far mountain wall, snow-loaded firs, a trail of hard snow with wind ridges; its left side keeps a few bare Forest trunks thinning out),
rooms/forest/chunks/n0.tscn, rooms/forest/join_snow.json and rooms/forest/join_snow.tscn.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r27"))
from w_kit import (ROOT, canvas, fill, no_gold, paste, rgb, rng, save)  # noqa: E402
import w_forest as F  # noqa: E402

OUT = ROOT / "art" / "arenas" / "forest"
N_X0, N_X1 = 4800, 5440
Y0 = -360
FR = 320 - Y0
THIN_L = (3950, 4330)
SFG_X = int(1.5 * THIN_L[0])


def snow_fg() -> np.ndarray:
    W = 640 + 560 + 200
    c = canvas(W, 720)
    r = rng(801)
    ink = rgb("0b1220")
    x = 640
    k = 0
    while x < 640 + 560:
        w = int(max(6, 22 - k * 3 + r.integers(-3, 4)))  # the trunks thin as he goes: each narrower, the gaps wider
        off = 0.0
        for y in range(0, 720):
            off = max(-3.0, min(3.0, off + r.normal(0, 0.3)))
            fill(c, x + int(off), y, x + int(off) + w, y + 1, ink)
        x += w + int(70 + k * 26 + r.integers(0, 20))
        k += 1
    return c


def fir(c: np.ndarray, cx: int, base: int, h: int, col: str, snow: str, seed: int) -> None:
    """A snow-loaded fir, wind-bent: stacked tiers leaning with the wind, a snow cap on each tier's top edge."""
    r = rng(seed)
    tiers = max(3, h // 14)
    for i in range(tiers):
        ty = base - int(h * (i + 1) / tiers)
        half = int((tiers - i) * 4 + 3)
        lean = int(i * 0.8)
        for y in range(ty, ty + 16):
            t = (y - ty) / 16.0
            hw = int(half * t) + 1
            fill(c, cx - hw + lean, y, cx + hw + lean + 1, y + 1, rgb(col))
        fill(c, cx - half // 2 + lean, ty + 4, cx + half // 2 + lean, ty + 6, rgb(snow))
    fill(c, cx - 1, base - 6, cx + 2, base, rgb("1a2030"))


def snow_screen() -> np.ndarray:
    W = N_X1 - N_X0
    c = canvas(W, 720)
    bands = [("161c30", 0), ("1e2640", 320), ("283252", 420), ("343f62", 490), ("424c72", 550), ("4e5a80", 600)]
    for i, (col, y0) in enumerate(bands):
        y1 = bands[i + 1][1] if i + 1 < len(bands) else 720
        c[y0:y1, :, :3] = rgb(col)
        c[y0:y1, :, 3] = 255
    r = rng(811)
    for i in range(1, len(bands)):
        yb = bands[i][1]
        for x in range(W):
            d = int(round(2 * np.sin(x / (29.0 + i * 3)) + r.normal(0, 0.4)))
            if d > 0:
                c[yb:yb + d, x, :3] = rgb(bands[i - 1][0])
    # the far mountain wall with its snow line (the next area's hint), then a nearer ridge
    # far peaks: a jagged random-walk ridge (slopes of ~1-2 px a px, peaks every 60-140 px), snow lying on the upper slopes in steps
    def ridge(seed: int, base: int, amp: int) -> np.ndarray:
        rr = rng(seed)
        hs = np.zeros(W, dtype=int)
        h = base
        x = 0
        up = True
        while x < W:
            run = int(rr.integers(30, 70))
            for i in range(run):
                if x >= W:
                    break
                h += int(rr.integers(1, 3)) * (1 if up else -1)
                h = int(np.clip(h, base - amp, base + amp))
                hs[x] = h
                x += 1
            up = not up
        return hs
    far_h = ridge(831, 150, 50)
    for x in range(W):
        fill(c, x, FR - 40 - far_h[x], x + 1, FR, rgb("2a3352"))
        cap = max(0, far_h[x] - 140)  # snow only high up
        if cap > 0:
            fill(c, x, FR - 40 - far_h[x], x + 1, FR - 40 - far_h[x] + min(cap, 14), rgb("4e5a7e"))
    near_h = ridge(832, 60, 18)
    for x in range(W):
        fill(c, x, FR - 10 - near_h[x], x + 1, FR, rgb("222a44"))
        fill(c, x, FR - 10 - near_h[x], x + 1, FR - 9 - near_h[x], rgb("3e4a6c"))
    for i, x in enumerate(range(170, W, 70)):
        fir(c, x + int(r.integers(-10, 10)), FR - 4, int(80 + r.integers(0, 50)), "141a2c", "56628a", 820 + i)
    # the trail: hard snow, wind ridges (sastrugi) running with the wind, the walk line its top
    for x in range(W):
        c[FR:720, x, :3] = rgb("2e3858")
        c[FR:720, x, 3] = 255
        c[FR, x, :3] = rgb("6a7698")
    for k in range(30):
        rx = int(r.integers(0, W))
        ry = FR + int(r.integers(3, 30))
        for i in range(int(r.integers(14, 40))):
            if rx + i < W:
                fill(c, rx + i, ry - i // 12, rx + i + 1, ry - i // 12 + 1, rgb("46527a"))
    # the Forest's last bare trunks thinning out on the left: dark, fewer, thinner; the sky starts behind the last
    EDGE = 120
    c[:FR, :EDGE, 3] = 0
    for i, (x, w) in enumerate(((-4, 40), (46, 30), (96, 30))):
        t = F.gen(f"forest_trunk_{i}")
        tt = F.tall_trunk(t, FR + 6, 900 + i)
        F.to_ramp(tt, ["070e15", "0c1823", "12242f"])
        paste(c, tt, x, FR + 6 - tt.shape[0])
    # the loam crosses into snow over 160 px by an ordered dither
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    for x in range(0, 160):
        for y in range(FR, 720):
            if x / 160.0 < bay[y % 4, x % 4]:
                c[y, x, :3] = rgb("0c1823") if y > FR else rgb("193340")
    no_gold(c)
    return c


def main() -> None:
    save(snow_fg(), OUT / "snow_fg.png")
    save(snow_screen(), OUT / "n0_play.png")
    lines = ["[gd_scene load_steps=3 format=3]", "",
             '[ext_resource type="Script" path="res://game/world/forest/forest_chunk.gd" id="1_chunk"]',
             '[ext_resource type="Texture2D" path="res://art/arenas/forest/n0_play.png" id="2_play"]', "",
             '[node name="N0" type="Node2D"]', 'script = ExtResource("1_chunk")', f"width = {float(N_X1 - N_X0)}", "greybox = false", f"top = {float(Y0)}", "",
             '[node name="Play" type="Sprite2D" parent="."]', "z_index = -10", 'texture = ExtResource("2_play")', "centered = false",
             f"position = Vector2(0, {Y0})", "texture_filter = 1"]
    (F.CHUNKS / "n0.tscn").write_text(chr(10).join(lines) + chr(10))
    base = json.loads((ROOT / "rooms" / "forest" / "forest.json").read_text())
    chunks = [c for c in base["chunks"] if c["id"] in ("s5", "s6")]
    chunks.append({"id": "n0", "path": "res://rooms/forest/chunks/n0.tscn", "x0": N_X0, "x1": N_X1})
    layers = list(base["layers"]) + [{"id": "fgj", "path": "res://art/arenas/forest/snow_fg.png", "scroll": 1.5, "emit": False, "x": SFG_X}]
    data = dict(base)
    data.update({"_about": "Run 28 W: the second join proof (tools/r28/w_join_snow.py): the Forest's last screens into a greybox Snow screen.",
                 "chunks": chunks, "layers": layers, "start_x": 3300, "land_drop_px": 0,
                 "grade": [[4200, 1.0, 1.0, 1.0], [4900, 0.84, 0.9, 1.1]], "snow": [[4000, 0], [4500, 12], [5000, 70]],
                 "climb": [], "climb_x": [0, 0]})
    (ROOT / "rooms" / "forest" / "join_snow.json").write_text(json.dumps(data, indent=1))
    t = (ROOT / "rooms" / "forest" / "join_village.tscn").read_text().replace("join_village.json", "join_snow.json")
    (ROOT / "rooms" / "forest" / "join_snow.tscn").write_text(t)
    print("join snow ok", SFG_X)


if __name__ == "__main__":
    main()
