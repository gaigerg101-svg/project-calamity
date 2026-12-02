"""Run 28 lane W: the seamless join proof, the Forest's far edge into a greybox Village (joins.md 3.3). Take 2 (the critic failed take 1:
a hard vertical line where the teal backdrop ended beside flat purple sky; a ruler-straight trunk top; a checker of dirt; a flat orange
lamp rectangle; the camera stopping dead). Take 1's tool: tools/r28/w_join_take1.py.

  * the Village's backdrop is its OWN layer (vb, scroll 0.7, in front of the Forest's painted bands): it slides in from the right, its
    left edge a drawn treeline thinning into the dusk sky (the two backdrops overlap by a screen; nothing ends on a straight line);
  * the foreground pass: 4 wide near-black trunks with a ragged leafy top on the 1.5 layer (join_fg), covering 60-80% of the frame for
    ~1 s exactly while the treeline crosses mid-screen;
  * the ground: the Forest's loam into packed earth through laid floor pieces and grass tufts (no dither checker); lanterns light the
    earth they stand on (lit texture, never a flat rectangle);
  * the Village is two screens wide, so the camera never stops in the strip.

  python tools/r28/w_join.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r27"))
from w_kit import (ROOT, canvas, fill, no_gold, paste, rgb, rng, save, ember)  # noqa: E402
from PIL import Image as _I  # noqa: E402,F401
import w_forest as F  # noqa: E402

OUT = ROOT / "art" / "arenas" / "forest"
V_X0, V_X1 = 4800, 6080  # the Village: two screens
Y0 = -360
FR = 320 - Y0
VB_SCROLL = 0.7  # the code backdrop's scroll; the painted one uses PAINT_SCROLL
PAINT_SCROLL = 640.0 / (V_X1 - 640 - 3900)  # the painting enters at the right edge at L 3900 and fills the frame exactly at the end
VB_IN_L = 3900  # the camera's left when the Village backdrop's left edge enters at the screen's right edge
VB_X = int(640 + VB_SCROLL * VB_IN_L)  # its plate offset (screen x of plate p = p + VB_X - 0.7 L)
TREE_W = 256  # the treeline that thins into the sky at the backdrop's left (the painted piece's width)
PASS_L = 4300  # the foreground pass is centred on the screen when the camera's left is here (the treeline at mid-screen)
JFG_X = int(1.5 * PASS_L + 320 - 400)  # join_fg's plate offset: its trunk group (200..600 in the strip) centred at PASS_L


def join_fg() -> np.ndarray:
    """Take 3: 7 narrower dark trunks (16-30 px) with 26-44 px gaps (he is never hidden > 30% for > 0.5 s: a trunk crosses his 20 px in
    ~0.1 s at the layer's 312 px/s), textured with our bark (darkened) and a 1 px warm rim on the Village side, a ragged leafy top and
    fern feet: ~60% of the frame for about a second."""
    W = 900
    c = canvas(W, 720)
    r = rng(731)
    ink = rgb("070e15")
    x = 200
    gaps = [30, 78, 34, 96, 40]  # irregular: pairs and wide gaps (an even run of trunks read as bars of a cage)
    for k in range(5):
        w = int(r.integers(14, 35))
        bark = F._bark(900 + k)
        off = 0.0
        for y in range(0, 720):
            off = max(-3.0, min(3.0, off + r.normal(0, 0.3)))
            flare = int(6 * max(0.0, (y - 650) / 70.0) ** 2)
            xa = x + int(off) - flare
            ww = w + 2 * flare
            for xx in range(xa, xa + ww):
                col = ink
                if bark is not None:
                    bx0, bx1, barr = bark
                    bp = barr[y % barr.shape[0], bx0 + int((xx - xa) / max(1, ww - 1) * (bx1 - bx0 - 1))]
                    if bp[3] > 0:
                        lb = 0.2126 * bp[0] + 0.7152 * bp[1] + 0.0722 * bp[2]
                        col = rgb("12242f") if lb > 70 else (rgb("0c1823") if lb > 40 else ink)
                if 0 <= xx < W:
                    c[y, xx, :3] = col
                    c[y, xx, 3] = 255
            if 0 <= xa + ww - 1 < W:
                c[y, xa + ww - 1, :3] = rgb("6b4a3a")  # the lanterns' warm rim on the Village side
        x += w + gaps[k]
    for k in range(240):  # leaf clusters hanging into the frame's top: clumps, never a ruler line
        lx = 180 + int(r.integers(0, x - 160))
        ly = 360 + int(r.integers(0, 30))
        cw, ch = int(r.integers(4, 12)), int(r.integers(3, 8))
        for yy in range(ch):
            span = int(cw * (1 - abs(yy - ch / 2) / (ch / 2 + 0.5)))
            fill(c, lx - span // 2, ly + yy, lx + span // 2 + 1, ly + yy + 1, ink)
    for k in range(90):  # ferns at the bottom edge
        fx = 180 + int(r.integers(0, x - 160))
        for j in range(int(r.integers(8, 24))):
            d = j // 3 * (1 if k % 2 else -1)
            fill(c, fx + d, 719 - j, fx + d + 2, 720 - j, ink)
    return c


def village_backdrop() -> tuple[np.ndarray, np.ndarray]:
    """The Village's own backdrop (vb, scroll 0.7): dusk sky, far hills, the Lantern Mast as a warm tick, houses at mid distance with lit
    windows; its first TREE_W px a treeline of dark trunks thinning into the sky (dense, then sparse), the sky between them."""
    W = TREE_W + 640 + int(VB_SCROLL * (V_X1 - 640 - VB_IN_L)) + 40
    c = canvas(W, 720)
    e = canvas(W, 720)
    bands = [("221a3d", 0), ("31244f", 330), ("443060", 400), ("5b3d6e", 450), ("774a78", 500), ("94587a", 545), ("b0687a", 590)]
    for i, (col, y0) in enumerate(bands):
        y1 = bands[i + 1][1] if i + 1 < len(bands) else 720
        c[y0:y1, :, :3] = rgb(col)
        c[y0:y1, :, 3] = 255
    r = rng(741)
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    for i in range(1, len(bands)):  # each band join an 8-row ordered dither (take 3: "six hard flat sky bands")
        yb = bands[i][1]
        for yy in range(yb - 4, yb + 4):
            t = (yy - (yb - 4)) / 8.0
            for x in range(W):
                c[yy, x, :3] = rgb(bands[i][0]) if t > bay[yy % 4, x % 4] else rgb(bands[i - 1][0])
    for x in range(W):
        h = int(18 + 8 * np.sin(x / 41.0) + 4 * np.sin(x / 13.0))
        c[FR - 60 - h:FR + 40, x, :3] = rgb("31244f")
    for idx, x, flip in ((0, TREE_W + 60, False), (2, TREE_W + 200, True), (1, TREE_W + 430, False), (3, TREE_W + 600, True)):
        p = F.GEN / f"town_house_{idx}.png"
        if not p.exists():
            continue
        h = F.gen(f"town_house_{idx}")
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
    # the treeline: our painted Forest edge (join_treeline, style: O's forest shot), dense at the left, thinning into the sky; above it
    # the canopy's dark mass, also thinning (its lower edge ragged), so the painting's top row is never seen as a cut
    tl = F.GEN / "join_treeline.png"
    if tl.exists():
        t_ = np.asarray(Image.open(tl).convert("RGBA")).astype(np.float32).copy()
        t_[..., 3] = np.where(t_[..., 3] >= 128, 255, 0)
        t_[..., :3] *= 0.8
        paste(c, t_, 0, FR + 24 - t_.shape[0])
        top_row = FR + 24 - t_.shape[0]
    else:
        top_row = FR - 200
    for x in range(0, TREE_W + 40):
        t = min(1.0, x / float(TREE_W))
        base = int(top_row + 26 - 230 * t * t + 8 * np.sin(x / 6.0) + r.integers(0, 6))
        if base > 0:
            fill(c, x, 0, x + 1, base, rgb("070e15"))
            fill(c, x, max(0, base - 4), x + 1, base, rgb("0c1823"))
            if x % 7 < 4:  # leaf clumps on the edge (take 3: no hanging 1 px strands: they read as a barcode)
                fill(c, x, base, x + 1, base + 2 + (x * 3) % 4, rgb("0c1823"))
    # the backdrop's own left edge: a ragged, dithered tree-mass end over the Forest's bands behind it (never a straight line)
    for y in range(c.shape[0]):
        cut = int(18 + 10 * np.sin(y / 9.0) + 6 * np.sin(y / 3.1))
        c[y, :cut, 3] = 0
        e[y, :cut, 3] = 0
        for x in range(cut, cut + 16):
            if (x - cut) / 16.0 < bay[y % 4, x % 4]:
                c[y, x, 3] = 0
    ember(e)
    no_gold(c)
    return c, e


def village_ground() -> tuple[np.ndarray, np.ndarray]:
    """The play slice of the Village (two screens): the Forest's loam laid as floor pieces for 200 px, then packed earth with grass tufts,
    a fence, two lanterns lighting the earth under them. Transparent above the ground: the backdrop is vb."""
    W = V_X1 - V_X0
    c = canvas(W, 720)
    e = canvas(W, 720)
    r = rng(751)
    for x in range(W):
        c[FR:720, x, :3] = rgb("2a1f24")
        c[FR:720, x, 3] = 255
        c[FR, x, :3] = rgb("5b3d4e")
    for k in range(W // 3):  # pebbles, clods and darker patches in the earth (texture, not a flat block)
        px, py = int(r.integers(0, W)), FR + 2 + int(r.integers(0, 34))
        cw = int(r.integers(1, 4))
        fill(c, px, py, px + cw, py + 1 + cw // 2, rgb("3a2a30") if r.random() < 0.6 else rgb("1e1619"))
    for x in range(W):  # grass tufts on the earth's top (greener near the Forest, thinner on the path)
        if r.random() < (0.5 if x < 400 else 0.18):
            h = int(r.integers(1, 5))
            fill(c, x, FR - h, x + 1, FR, rgb("2c545b") if x < 300 else rgb("3b4a48"))
    segs = []
    for i in (0, 2, 3):
        p = F.GEN / f"forest_floor_{i}.png"
        if p.exists():
            g = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32).copy()
            g[..., 3] = np.where(g[..., 3] >= 128, 255, 0)
            surf = int(np.argmax((g[..., 3] > 0).mean(axis=1) > 0.6))
            segs.append((g, surf))
    x = -20
    k = 0
    while segs and x < 330:  # the Forest's floor running out into the earth: pieces thinning (rows dropped from the right), ragged
        g, surf = segs[k % len(segs)]
        g = g.copy()
        for col in range(g.shape[1]):
            t = (x + col - 120) / 210.0
            if t > 0:  # the loam sinks under the earth: its top row drops below the earth's line, ragged per column
                cut = surf + int(t * 40) + int(r.integers(-2, 3))
                g[:max(0, cut), col, 3] = 0
        paste(c, g, x, FR - surf)
        x += g.shape[1] - 6
        k += 1
    for x in range(260, W, 13):
        fill(c, x, FR - 26, x + 3, FR, rgb("3b221f"))
    fill(c, 260, FR - 20, W, FR - 18, rgb("3b221f"))
    fill(c, 260, FR - 12, W, FR - 10, rgb("3b221f"))
    lp = F.GEN / "town_props_10.png"
    if lp.exists():
        post = F.gen("town_props_10")
        for x in (380, 900):
            paste(c, post, x, FR - post.shape[0])
            glow = (post[..., 0] > 150) & (post[..., 0] > post[..., 2] + 40) & (post[..., 3] > 0)
            ew = np.zeros_like(post)
            ew[glow] = post[glow]
            paste(e, ew, x, FR - post.shape[0])
            cx = x + post.shape[1] - 8
            for band, (half, k_) in enumerate(((44, 0.25), (22, 0.45))):  # lit earth: the texture brightened and warmed, two bands, ragged
                for y in range(FR - 2 + band, FR + 7 - band * 2):
                    j = int(r.integers(-3, 4))
                    xa, xb = max(0, cx - half + j), min(W, cx + half + j)
                    seg = c[y, xa:xb, :3]
                    seg[:] = np.clip(seg * (1 + k_) + rgb("c06a3e") * (0.25 * k_), 0, 255)
            for xx in range(x - 1, x + post.shape[1] + 1):
                c[FR:FR + 2, xx, :3] *= 0.5
    ember(e)
    no_gold(c)
    return c, e


def painted_backdrop() -> tuple[np.ndarray, np.ndarray] | None:
    """Take 4 (the lead: the 3 fails were the greybox Village's own edges): the Village backdrop is ONE painting (pro, O's style) with
    the Forest's edge thinning into the dusk sky on its left and the village with its lantern mast far right: no code sky, no code
    treeline. 640x360 plus its right 300 px again (cut at a sparse column, never mirrored) so it is wide enough for the 0.7 scroll; the
    left edge ragged and dithered over the Forest behind (its own dark trees meet the Forest's dark: no line). Lit windows and lanterns
    go to the emissive layer."""
    p = F.GEN / "join_village_paint_raw.png"
    if not p.exists():
        return None
    a = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32)[12:372, 24:664].copy()
    a[..., 3] = 255
    a[..., :3] = a[..., :3] * 0.85
    W = 640
    c = canvas(W, 720)
    c[360:] = a
    # the band above the painting (seen only if the camera rises): the painting's top row darkened into the canopy
    for y in range(359, -1, -1):
        c[y, :, :3] = c[y + 1, :, :3] * 0.985
        c[y, :, 3] = 255
    e = canvas(W, 720)
    f = c[..., :3]
    lit = (f[..., 0] > 190) & (f[..., 1] > 120) & (f[..., 0] > f[..., 2] + 50) & (np.arange(720)[:, None] > 360 + 120)
    e[lit] = c[lit]
    bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0
    for y in range(720):
        cut = int(18 + 10 * np.sin(y / 9.0) + 6 * np.sin(y / 3.1))
        c[y, :cut, 3] = 0
        e[y, :cut, 3] = 0
        for x in range(cut, cut + 16):
            if (x - cut) / 16.0 < bay[y % 4, x % 4]:
                c[y, x, 3] = 0
    ember(e)
    no_gold(c)
    return c, e


def main() -> None:
    save(join_fg(), OUT / "join_fg.png")
    pb = painted_backdrop()
    vb, vbe = pb if pb is not None else village_backdrop()
    save(vb, OUT / "join_vb.png")
    save(vbe, OUT / "join_vb_emit.png")
    v, ve = village_ground()
    save(v, OUT / "v0_play.png")
    save(ve, OUT / "v0_play_emit.png")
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
    chunks = [c for c in base["chunks"] if c["id"] in ("s4", "s5", "s6")]
    chunks.append({"id": "v0", "path": "res://rooms/forest/chunks/v0.tscn", "x0": V_X0, "x1": V_X1})
    # the Forest's own front layer carries the arena's threshold wall: not here (two passes in a row read as a cage)
    vs = PAINT_SCROLL if pb is not None else VB_SCROLL
    vx = int(round(640 + vs * 3900)) if pb is not None else VB_X
    layers = [l for l in base["layers"] if l["id"] != "fg"] + [
        {"id": "vb", "path": "res://art/arenas/forest/join_vb.png", "scroll": vs, "emit": False, "x": vx},
        {"id": "vb_emit", "path": "res://art/arenas/forest/join_vb_emit.png", "scroll": vs, "emit": True, "x": vx},
        {"id": "fgj", "path": "res://art/arenas/forest/join_fg.png", "scroll": 1.5, "emit": False, "x": JFG_X}]
    data = dict(base)
    data.update({"_about": "Run 28 W: the join proof (tools/r28/w_join.py): the Forest's last screens into a greybox Village (take 2).",
                 "chunks": chunks, "layers": layers, "start_x": 2900, "land_drop_px": 0, "stream_ahead": 2,
                 "grade": [[4100, 1.0, 1.0, 1.0], [4700, 1.06, 0.88, 0.78]], "climb": [], "climb_x": [0, 0]})
    (ROOT / "rooms" / "forest" / "join_village.json").write_text(json.dumps(data, indent=1))
    print("join ok vb_x", VB_X, "jfg_x", JFG_X, "vb_w", vb.shape[1])


if __name__ == "__main__":
    main()
