"""Run 28 lane W: the seamless join proof, the Forest's far edge into a greybox Village screen (joins.md 3.3): the trunks thicken into a
foreground wall for ~1 s at run speed (front layer 1.5, trunks 12-28 px, gaps >= 56: he stays > 70% visible), the rear layers' grade
warms by camera x (AreaGrade keys), the first lanterns stand in the Village (each a prop with a banded pool, no halo). No black, no cut.

  python tools/r28/w_join.py

Writes art/arenas/forest/join_fg.png (the threshold wall strip, placed at plate x JFG_X on the 1.5 layer), art/arenas/forest/v0_play.png
(+ _emit; the Village screen: dusk sky, house silhouettes, the Lantern Mast as a warm tick far off, packed earth, a fence, two lanterns;
its first 140 px dither into the Forest behind it), rooms/forest/chunks/v0.tscn and rooms/forest/join_village.json (s5, s6, v0).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r27"))
from w_kit import (ROOT, canvas, fill, no_gold, paste, rgb, rng, save, as_array, ember)  # noqa: E402
import w_forest as F  # noqa: E402

OUT = ROOT / "art" / "arenas" / "forest"
V_X0, V_X1 = 4800, 5440
Y0 = -360
FR = 320 - Y0
WALL_L = (3950, 4330)  # the camera's left while the wall passes the screen (gone before the camera stops at 4800)
JFG_X = int(1.5 * WALL_L[0])


def join_fg() -> np.ndarray:
    W = int(1.5 * (WALL_L[1] - WALL_L[0])) + 640 + 200
    c = canvas(W, 720)
    r = rng(701)
    x = 640  # the first trunk enters from the right edge when the camera's left is WALL_L[0]
    ink = rgb("070e15")
    rim = rgb("0c1823")
    while x < 640 + 560:
        w = int(r.integers(12, 29))
        off = 0.0
        for y in range(0, 720):
            off += r.normal(0, 0.3)
            off = max(-3.0, min(3.0, off))
            ww = w + int(10 * max(0.0, (y - 640) / 80.0) ** 2)
            xa = x + int(off)
            fill(c, xa, y, xa + ww, y + 1, ink)
            fill(c, xa + ww - 1, y, xa + ww, y + 1, rim)
        x += w + int(r.integers(56, 74))
    return c


def village() -> tuple[np.ndarray, np.ndarray]:
    W = V_X1 - V_X0
    c = canvas(W, 720)
    e = canvas(W, 720)
    # the dusk sky over the clearing (yard ramp, no gold steps), bands with ragged edges
    bands = [("221a3d", 0), ("31244f", 330), ("443060", 400), ("5b3d6e", 450), ("774a78", 500), ("94587a", 545), ("b0687a", 590)]
    for i, (col, y0) in enumerate(bands):
        y1 = bands[i + 1][1] if i + 1 < len(bands) else 720
        c[y0:y1, :, :3] = rgb(col)
        c[y0:y1, :, 3] = 255
    r = rng(711)
    for i in range(1, len(bands)):
        yb = bands[i][1]
        for x in range(W):
            d = int(round(2 * np.sin(x / (23.0 + i * 4)) + r.normal(0, 0.4)))
            if d > 0:
                c[yb:yb + d, x, :3] = rgb(bands[i - 1][0])
    # far hills, then the Lantern Mast: a warm tick far off (the Village's landmark, first seen here)
    for x in range(W):
        h = int(18 + 8 * np.sin(x / 41.0) + 4 * np.sin(x / 13.0))
        c[FR - 60 - h:FR, x, :3] = rgb("31244f")
    mx = 470
    fill(c, mx, FR - 150, mx + 3, FR - 60, rgb("221a3d"))
    for k in range(6):
        fill(c, mx - 3 + (k % 2) * 6, FR - 146 + k * 10, mx - 1 + (k % 2) * 6, FR - 144 + k * 10, rgb("c97f6e"))
        fill(e, mx - 3 + (k % 2) * 6, FR - 146 + k * 10, mx - 1 + (k % 2) * 6, FR - 144 + k * 10, rgb("c97f6e"))
    # houses at mid distance (the town's small houses, dimmer: the same people's houses), some windows lit
    for idx, x, flip in ((0, 170, False), (2, 300, True), (1, 520, False)):
        h = F.gen(f"town_house_{idx}") if (F.GEN / f"town_house_{idx}.png").exists() else None
        if h is None:
            continue
        if flip:
            h = h[:, ::-1].copy()
        win = (h[..., 0] > 228) & (h[..., 1] > 195) & (h[..., 3] > 0)
        lit = h[win].copy()
        h[..., :3] = h[..., :3] * np.array([0.5, 0.45, 0.6], dtype=np.float32) + np.array([10, 6, 22], dtype=np.float32)
        h[win] = lit * np.array([0.8, 0.62, 0.5, 1.0], dtype=np.float32)
        paste(c, h, x, FR - 18 - h.shape[0])
        ew = np.zeros_like(h)
        ew[win] = h[win]
        paste(e, ew, x, FR - 18 - h.shape[0])
    # a fence line (the Forest's trunks thin into it), packed earth
    for x in range(0, W, 13):
        fill(c, x, FR - 26, x + 3, FR, rgb("3b221f"))
    fill(c, 0, FR - 20, W, FR - 18, rgb("3b221f"))
    fill(c, 0, FR - 12, W, FR - 10, rgb("3b221f"))
    for x in range(W):
        c[FR:720, x, :3] = rgb("2a1f24")
        c[FR:720, x, 3] = 255
        c[FR, x, :3] = rgb("5b3d4e")
        if r.random() < 0.3:
            c[FR + 1 + int(r.integers(0, 12)), x, :3] = rgb("3a2a30")
    # the first lanterns: posts on the walk line, each lighting a wide flat pool of earth (never a halo)
    lp = F.GEN / "town_props_10.png"
    if lp.exists():
        post = F.gen("town_props_10")
        for x in (90, 380):
            paste(c, post, x, FR - post.shape[0])
            glow = (post[..., 0] > 150) & (post[..., 0] > post[..., 2] + 40) & (post[..., 3] > 0)
            ew = np.zeros_like(post)
            ew[glow] = post[glow]
            paste(e, ew, x, FR - post.shape[0])
            cx = x + post.shape[1] - 8
            for band, (half, k) in enumerate(((40, 0.16), (20, 0.3))):
                for y in range(FR - 6 + band * 2, FR + 5 - band * 2):
                    xa, xb = max(0, cx - half), min(W, cx + half)
                    seg = c[y, xa:xb, :3]
                    seg[:] = seg * (1 - k) + rgb("c06a3e") * k
            for xx in range(x - 1, x + post.shape[1] + 1):
                if 0 <= xx < W:
                    c[FR:FR + 2, xx, :3] *= 0.5
    # the ground: the Forest's black loam crosses into packed earth over 200 px by an ordered dither (no step at the chunk's edge)
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    for x in range(0, 200):
        for y in range(FR, 720):
            if x / 200.0 < bay[y % 4, x % 4]:
                c[y, x, :3] = rgb("0c1823") if y > FR else rgb("21434d")
    # the Forest's edge: the clearing's sky starts behind a cluster of trunks (the last one covers the sky's edge: the puzzle piece, no seam);
    # left of it the Forest's own strips show between the trunks
    EDGE = 150
    c[:FR, :EDGE, 3] = 0
    e[:FR, :EDGE, 3] = 0
    r2 = rng(721)
    for i, x in enumerate((-6, 34, 70, 104, 128)):
        t = F.gen(f"forest_trunk_{i % 4}")
        if i % 2:
            t = t[:, ::-1].copy()
        tt = F.tall_trunk(t, FR + 6, 800 + i)
        v = F.veins(tt)
        F.to_ramp(tt, ["070e15", "0c1823", "12242f", "193340"])
        tt[v, :3] = rgb("12242f")
        if i == 4:  # the last trunk is wide enough to cover x EDGE (it stands in front of the sky's first column)
            xs = np.nonzero(tt[..., 3].max(axis=0))[0]
            assert xs.size and x + xs.min() < EDGE - 4 and x + xs.max() > EDGE + 4, (x, xs.min(), xs.max())
        paste(c, tt, x, FR + 6 - tt.shape[0])
    ember(e)
    no_gold(c)
    return c, e


def main() -> None:
    save(join_fg(), OUT / "join_fg.png")
    v, ve = village()
    save(v, OUT / "v0_play.png")
    save(ve, OUT / "v0_play_emit.png")
    F.CHUNKS.mkdir(parents=True, exist_ok=True)
    lines = ["[gd_scene load_steps=4 format=3]", "",
             '[ext_resource type="Script" path="res://game/world/forest/forest_chunk.gd" id="1_chunk"]',
             '[ext_resource type="Texture2D" path="res://art/arenas/forest/v0_play.png" id="2_play"]',
             '[ext_resource type="Texture2D" path="res://art/arenas/forest/v0_play_emit.png" id="3_emit"]', "",
             '[node name="V0" type="Node2D"]', 'script = ExtResource("1_chunk")', f"width = {float(V_X1 - V_X0)}", "greybox = false", f"top = {float(Y0)}", "",
             '[node name="Play" type="Sprite2D" parent="."]', "z_index = -10", 'texture = ExtResource("2_play")', "centered = false",
             f"position = Vector2(0, {Y0})", "texture_filter = 1", "",
             '[node name="PlayEmit" type="Sprite2D" parent="."]', "z_index = -9", "self_modulate = Color(1.5, 1.5, 1.5, 1)",
             'texture = ExtResource("3_emit")', "centered = false", f"position = Vector2(0, {Y0})", "texture_filter = 1"]
    (F.CHUNKS / "v0.tscn").write_text(chr(10).join(lines) + chr(10))
    base = json.loads((ROOT / "rooms" / "forest" / "forest.json").read_text())
    chunks = [c for c in base["chunks"] if c["id"] in ("s5", "s6")]
    chunks.append({"id": "v0", "path": "res://rooms/forest/chunks/v0.tscn", "x0": V_X0, "x1": V_X1})
    layers = list(base["layers"]) + [{"id": "fgj", "path": "res://art/arenas/forest/join_fg.png", "scroll": 1.5, "emit": False, "x": JFG_X}]
    data = dict(base)
    data.update({"_about": "Run 28 W: the join proof (tools/r28/w_join.py): the Forest's last screens into a greybox Village screen.",
                 "chunks": chunks, "layers": layers, "start_x": 3300, "land_drop_px": 0,
                 "grade": [[4300, 1.0, 1.0, 1.0], [4900, 1.08, 0.86, 0.74]], "climb": [], "climb_x": [0, 0]})
    (ROOT / "rooms" / "forest" / "join_village.json").write_text(json.dumps(data, indent=1))
    print("join ok", JFG_X)


if __name__ == "__main__":
    main()
