#!/usr/bin/env python3
"""Run 56 lane P (REBUILD.md): the Mill Yard's GROUND, baked offline per 640 px screen from lane T's space (rooms/story/spaces/training56.tscn:
room_w, floor_y, floor_gaps), so the trodden path's top edge IS the collision's (y = floor_y) and every channel sits exactly over a floor gap.
  python tools/r56p/millyard_kit.py [--scene <training56.tscn>] [--material proofs/r56/p/raw/p02/p02_3.png]
Writes art/arenas/training56/kit_ground_NN.png (640 x H, its top at world y = floor_y - TOP) and data/world_r56/polish/story/training56.json
(one line per piece; tools/r56p/millyard_fg.py adds the foreground lines). Style: docs/goal56/MILLYARD_STYLE.md (lane B).

What is drawn (light from the LEFT, the ramps of MILLYARD_STYLE section 3; colours only from those ramps):
- the earth body: the PixelLab material's LIGHTNESS (create_image_pro, B's style image; P02) picks a step of the ground ramp, darker with depth,
  two tilings of it (the second mirrored and offset) mixed by a slow noise: the eye finds no repeat period (Run 44 A's method);
- the path: the top rows lit (the trodden top lightest, a 1 px dark line under the lit lip where the earth starts), pebbles from the material;
- the channels (the race's side channels: the lesson ditches): the lips round down into the cut, the cut's back wall one ramp step darker and
  calmer (recessed), the walls' faces lit on the right lip (it faces the low sun), a bed of mud and a hand of dark water with sparse glints at
  the catch floor (floor_y + 120); OPAQUE from the top edge to the picture's bottom everywhere (lane B's near bases sink behind it to y 344).
"""
from __future__ import annotations

import json
import os
import re
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT_DIR = os.path.join(ROOT, "art", "arenas", "training56")
DATA = os.path.join(ROOT, "data", "world_r56", "polish", "story", "training56.json")
T_SCENE = "C:/Users/gaige/calamity-demo-3-r56t/rooms/story/spaces/training56.tscn"
TOP = 8          # px of picture above the walk line (the lip's grains)
H = 176          # picture height: floor_y - TOP .. floor_y + 168 (the catch floor at +120 and its bed, then earth to below any camera)
CATCH = 120      # StorySpace: the catch floor lies 120 px under a gap

C = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))  # noqa: E731
INK = C("#0b0912")
NIGHT = C("#1a1526")
GROUND = [C(h) for h in ("#13121c", "#1d1b29", "#292636", "#383345")]
STONE = [C(h) for h in ("#1d1b29", "#292636", "#383345", "#4b4357", "#5f5465", "#75646f")]
PALE = [C(h) for h in ("#8d7578", "#a58983")]  # the path's lit top edge: the lightest line of the ground (the lead, 17:22)
WARM = C("#b0687a")
RIM = C("#774a78")
WATER = [C(h) for h in ("#1c1838", "#2a2450", "#3b3368")]
WATER_SKY = [C(h) for h in ("#5b3d6e", "#94587a")]
GLINT = C("#cdb2c0")
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16.0


def scene_numbers(path: str):
    s = open(path, encoding="utf-8").read()
    head = s[s.index('[node name="Training56"'):] if '[node name="Training56"' in s else s
    head = head[:head.find("\n[node", 10)] if "\n[node" in head[10:] else head
    rw = int(re.search(r"room_w = (\d+)", head).group(1)) if re.search(r"room_w = (\d+)", head) else 640
    fy = int(re.search(r"floor_y = (\d+)", head).group(1)) if re.search(r"floor_y = (\d+)", head) else 320
    gaps = []
    m = re.search(r"floor_gaps = Array\[Vector2\]\(\[(.*?)\]\)", head)
    if m:
        for a, b in re.findall(r"Vector2\(([-\d.]+), ([-\d.]+)\)", m.group(1)):
            gaps.append((int(float(a)), int(float(b))))
    return rw, fy, sorted(gaps)


def snoise(x: np.ndarray, y: np.ndarray, sx: float, sy: float, seed: int) -> np.ndarray:
    """A slow value noise in 0..1 (bilinear over a hashed lattice): no repeat the eye can find over a room."""
    gx, gy = x / sx, y / sy
    x0, y0 = np.floor(gx).astype(np.int64), np.floor(gy).astype(np.int64)
    fx, fy = gx - x0, gy - y0

    def h(i, j):
        v = (i * 374761393 + j * 668265263 + seed * 2147483647) & 0xFFFFFFFF
        v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((v ^ (v >> 16)) & 0xFFFF) / 65535.0

    a, b, c, d = h(x0, y0), h(x0 + 1, y0), h(x0, y0 + 1), h(x0 + 1, y0 + 1)
    sx_, sy_ = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    return (a * (1 - sx_) + b * sx_) * (1 - sy_) + (c * (1 - sx_) + d * sx_) * sy_


def material(path: str) -> np.ndarray:
    m = np.array(Image.open(path).convert("RGB")).astype(np.float32)
    L = 0.299 * m[..., 0] + 0.587 * m[..., 1] + 0.114 * m[..., 2]
    lo, hi = np.percentile(L, 3), np.percentile(L, 97)
    t = np.clip((L - lo) / max(1.0, hi - lo), 0.0, 1.0)
    h, w = t.shape
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)).astype(np.float32)
    wgt = np.clip(edge / (min(h, w) * 0.25), 0.0, 1.0)
    t2 = np.roll(np.roll(t, h // 2, axis=0), w // 2, axis=1)
    return (wgt * t + (1.0 - wgt) * t2).astype(np.float32)  # tileable


def bake(rw: int, fy: int, gaps: list, mat: np.ndarray) -> np.ndarray:
    W = rw + 640  # one screen past the room's end (the river bank's screen and the camera's right limit)
    top = fy - TOP
    ys, xs = np.mgrid[0:H, 0:W]
    wy = ys + top
    th, tw = mat.shape
    ta = mat[np.mod(wy, th), np.mod(xs + (wy // th) * 61, tw)]
    tb = mat[np.mod(wy + 41, th), np.mod(-(xs + 53) - (wy // th) * 37, tw)]
    mix = np.clip((snoise(xs, wy, 173, 97, 44) - 0.5) * 3.0 + 0.5, 0, 1)
    tv = ta * (1 - mix) + tb * mix
    img = np.zeros((H, W, 4), np.uint8)
    d = wy - fy  # depth under the walk line
    in_gap = np.zeros((H, W), bool)
    gap_id = -np.ones(W, np.int32)
    for k, (g0, g1) in enumerate(gaps):
        gap_id[g0:g1] = k
    for k, (g0, g1) in enumerate(gaps):
        in_gap[:, g0:g1] = True
    bay = BAY[ys % 4, xs % 4]
    # the earth body: the ground ramp by lightness, darker with depth (the first 40 px under the stones keep the two upper steps)
    deep = np.clip((d - 24) / 110.0, 0, 1) * 1.7
    tone = 0.5 + tv * 3.4 - deep
    idx = np.clip(np.floor(tone + bay * 0.999), 0, 3).astype(np.int32)
    body = np.array(GROUND, np.uint8)[idx]
    # the material's own marks kept as marks: its light spots are pebbles (lit top), its darkest streaks the strata's seams
    pv = tv - deep * 0.08
    q86, q95, q07 = np.percentile(pv, 86), np.percentile(pv, 95), np.percentile(tv, 7)
    body = np.where((pv > q86)[..., None], np.array(STONE[2], np.uint8), body)
    body = np.where((pv > q95)[..., None], np.array(STONE[3], np.uint8), body)
    body = np.where((tv < q07)[..., None], np.array(NIGHT, np.uint8), body)
    # the trodden path, d 0..7: lighter than the body (the stone ramp's middle), pebbles where the material is light
    worn = np.clip((snoise(xs, wy * 0 + fy, 37, 1, 71) - 0.55) * 4.0, 0, 1)  # long worn stretches, lighter (where feet go)
    path_tone = 2.0 + tv * 1.8 + worn * 0.9 - np.clip((d - 3) / 5.0, 0, 1) * 1.2
    pidx = np.clip(np.floor(path_tone + bay * 0.999), 2, 4).astype(np.int32)
    path = np.array(STONE, np.uint8)[pidx]
    col = np.where(((d >= 0) & (d < 9))[..., None], path, body)
    # the top edge: lit (light from the left), warm rim in places; a shadow line under the path where the edging stones start
    col = np.where((d == 0)[..., None], np.array(PALE[0], np.uint8), col)
    col = np.where(((d == 0) & (snoise(xs, wy, 19, 7, 9) > 0.64))[..., None], np.array(PALE[1], np.uint8), col)
    col = np.where(((d == 0) & (snoise(xs, wy, 7, 7, 10) > 0.86))[..., None], np.array(WARM, np.uint8), col)
    col = np.where((d == 1)[..., None], np.array(STONE[5], np.uint8), col)
    flecks = (d >= 1) & (d <= 3) & (snoise(xs, wy, 2, 1, 61) > 0.78) & (snoise(xs, wy, 41, 9, 62) > 0.35)  # grass in the path's edge
    col = np.where(flecks[..., None], np.array([C("#21434d"), C("#2c545b")], np.uint8)[(snoise(xs, wy, 1, 1, 63) > 0.6).astype(np.int32)], col)
    col = np.where(((d == 1) & (snoise(xs, wy, 17, 3, 12) > 0.6))[..., None], np.array(STONE[4], np.uint8), col)
    col = np.where(((d == 8) & (snoise(xs, wy, 13, 3, 4) > 0.58))[..., None], np.array(NIGHT, np.uint8), col)  # a broken shadow under the path
    # the stone edging: SET stones, sparse and uneven (a stone, then plain earth), each its own height and depth, lit top-left, ink outline
    rng = np.random.default_rng(5656)
    x = int(rng.integers(0, 20))
    while x < W:
        if rng.random() < 0.72:
            w = int(rng.integers(12, 31))
            h = int(rng.integers(7, 12))
            y0 = int(rng.integers(8, 13))
            x1 = min(W, x + w)
            if not in_gap[0, max(0, x - 3):min(W, x1 + 3)].any():
                for yy in range(y0, y0 + h):
                    r = TOP + yy
                    if r >= H:
                        break
                    for xx_ in range(x, x1):
                        first, last = xx_ == x, xx_ == x1 - 1
                        top_, bot = yy == y0, yy == y0 + h - 1
                        if (first or last) and (top_ or bot):
                            continue  # the rounded corner: the earth shows
                        if last or bot:
                            c = INK
                        elif top_:
                            c = STONE[5] if xx_ < x + (x1 - x) * 0.6 else STONE[4]
                        elif first:
                            c = STONE[4]
                        elif yy == y0 + h - 2:
                            c = STONE[1]
                        else:
                            t = float(tv[r, xx_]) + float(BAY[r % 4, xx_ % 4]) * 0.5
                            c = STONE[3] if t > 0.75 else STONE[2]
                        col[r, xx_] = c
            x = x1 + int(rng.integers(1, 4)) if rng.random() < 0.45 else x1 + int(rng.integers(8, 40))
        else:
            x += int(rng.integers(10, 60))
    solid = d >= 0  # opaque from the top edge down everywhere, the channels included (lane B: near bases sink behind it to y 344)
    # the channels (the race's side channels): worn rounded lips, a mud bank sloping down from the near (left) lip, the water's surface at
    # d 24 (a dark line, a pale sky highlight), the water below it darker with depth, the far bank's face behind (roots), its dark grass lip
    WS = 24
    for k, (g0, g1) in enumerate(gaps):
        wd = g1 - g0
        cx = slice(g0, g1)
        dd = d[:, cx]
        xx = xs[:, cx] - g0
        bwall_tone = 1.2 + tv[:, cx] * 1.2 - np.clip((dd - 4) / 30.0, 0, 1) * 1.4
        bidx = np.clip(np.floor(bwall_tone + bay[:, cx] * 0.999), 0, 2).astype(np.int32)
        cut = np.array(GROUND[:3], np.uint8)[bidx]
        grass = np.array([C("#0c1823"), C("#12242f"), C("#193340")], np.uint8)[np.clip(np.floor(snoise(xs[:, cx], dd, 3, 2, 31) * 2.4 + bay[:, cx] * 0.6), 0, 2).astype(np.int32)]
        cut = np.where(((dd >= 0) & (dd < 4))[..., None], grass, cut)
        cut = np.where((dd == 4)[..., None], np.array(STONE[4], np.uint8), cut)  # the far bank's lit lip, one step lighter (the readers, round 3)
        cut = np.where(((dd == 5) & (snoise(xs[:, cx], dd, 9, 2, 33) > 0.5))[..., None], np.array(STONE[3], np.uint8), cut)
        roots = (snoise(xs[:, cx], dd * 0 + 1, 2, 1, 34) > 0.8) & (dd > 5) & (dd < 5 + (snoise(xs[:, cx], dd * 0 + 1, 3, 1, 35) * 18).astype(np.int32))
        cut = np.where(roots[..., None], np.array(GROUND[0], np.uint8), cut)
        # the water: surface line at WS, a pale highlight in places, the body darker down to the bed
        wb = np.clip(np.floor(1.3 - np.clip((dd - WS - 3) / 30.0, 0, 1) * 1.3 + bay[:, cx] * 0.7), 0, 2).astype(np.int32)  # one step lit under the surface, then dark
        water = np.array(WATER, np.uint8)[wb]
        cut = np.where((dd > WS)[..., None], water, cut)
        streak = (dd > WS + 1) & (dd < WS + 9) & (snoise(xs[:, cx], dd, 5, 1, 36) > 0.78)
        cut = np.where(streak[..., None], np.array(WATER_SKY[0], np.uint8), cut)
        cut = np.where((dd == WS)[..., None], np.array(WATER_SKY[0], np.uint8), cut)  # the water line a step brighter: a gap reads as a gap
        hl = (dd == WS) & (snoise(xs[:, cx], dd, 4, 1, 37) > 0.4)
        cut = np.where(hl[..., None], np.array(WATER_SKY[1], np.uint8), cut)
        gl = (dd == WS) & (snoise(xs[:, cx], dd, 2, 1, 21) > 0.8)
        cut = np.where(gl[..., None], np.array(GLINT, np.uint8), cut)
        # the mud bank on the near (left) side: a slope from the lip down into the water, wet at its foot
        slope_x = (2 + dd * 0.42).astype(np.int32)
        mud = (dd >= 0) & (dd <= WS + 2) & (xx < slope_x)
        mtone = np.array([GROUND[1], GROUND[2], GROUND[3]], np.uint8)[np.clip(np.floor(1.2 + tv[:, cx] * 1.4 - np.clip(dd / 30.0, 0, 1) * 0.8 + bay[:, cx] * 0.8), 0, 2).astype(np.int32)]
        cut = np.where(mud[..., None], mtone, cut)
        edge = (dd >= 0) & (dd <= WS) & (xx == slope_x)
        cut = np.where(edge[..., None], np.array(NIGHT, np.uint8), cut)
        wet = (dd >= WS - 3) & (dd <= WS) & (xx < slope_x) & (xx >= slope_x - 3)
        cut = np.where(wet[..., None], np.array(STONE[4], np.uint8), cut)
        # the far (right) wall: its face lit by the low sun from the left, down to the water
        rface = (xx >= wd - 3) & (dd >= 0) & (dd < WS)
        cut = np.where(rface[..., None], np.array(STONE[4], np.uint8), cut)  # the far wall's face, lit by the low sun: one step lighter
        cut = np.where(((xx == wd - 4) & (dd >= 0) & (dd < WS))[..., None], np.array(STONE[2], np.uint8), cut)
        inside = (dd >= 0) & (dd < CATCH + 40)
        col[:, cx] = np.where(inside[..., None], cut, col[:, cx])
        for lx in list(range(max(0, g0 - 6), g0)) + list(range(g1, min(W, g1 + 6))):  # each lip's lit top edge one step lighter (the readers, round 3)
            col[TOP, lx] = np.array(PALE[1], np.uint8)
        # worn, rounded lips: the path's last 3 px each side slope down 1-2 px (the top line follows the curve)
        for side, lx0 in ((-1, g0 - 3), (1, g1)):
            for j in range(3):
                x_ = lx0 + j
                if not (0 <= x_ < W):
                    continue
                drop = (3 - j) if side < 0 else (j + 1)
                drop = max(0, drop - 1)
                for r in range(TOP, TOP + drop):
                    col[r, x_] = cut[r, 0] if False else np.array(GROUND[1], np.uint8)
                col[TOP + drop, x_] = np.array(PALE[1], np.uint8)
    img[..., :3] = col
    img[..., 3] = np.where(solid, 255, 0)
    # the grass lip: short tufts (2-4 px) ON the far side of the path at irregular spacing, never within 28 px of a channel's lip
    near_lip = np.zeros(W, bool)
    for g0, g1 in gaps:
        near_lip[max(0, g0 - 28):min(W, g1 + 28)] = True
    rng2 = np.random.default_rng(5657)
    x = int(rng2.integers(0, 30))
    GR = [C("#12242f"), C("#193340"), C("#21434d"), C("#2c545b")]
    while x < W - 8:
        if not near_lip[x:x + 8].any() and rng2.random() < 0.7:
            n = int(rng2.integers(2, 6))
            for b in range(n):
                bx = x + int(rng2.integers(0, 7))
                h = int(rng2.integers(2, 5))
                lean = int(rng2.integers(-1, 2))
                for t in range(h):
                    px_ = bx + (lean if t >= h - 1 else 0)
                    r = TOP - 1 - t
                    if 0 <= px_ < W and r >= 0:
                        c = GR[min(3, 1 + t)] if b % 2 == 0 else GR[min(3, t)]
                        if t == h - 1 and px_ % 3 == 0:
                            c = RIM  # the tip caught by the low sun
                        img[r, px_] = (*c, 255)
            x += int(rng2.integers(18, 70))
        else:
            x += int(rng2.integers(10, 40))
    return img


def main() -> int:
    a = sys.argv[1:]
    scene = a[a.index("--scene") + 1] if "--scene" in a else T_SCENE
    matp = a[a.index("--material") + 1] if "--material" in a else os.path.join(ROOT, "tools", "r56p", "src", "p02", "p02_3.png")
    rw, fy, gaps = scene_numbers(scene)
    mat = material(matp)
    img = bake(rw, fy, gaps, mat)
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(os.path.dirname(DATA), exist_ok=True)
    pieces = []
    n = (img.shape[1] + 639) // 640
    for i in range(n):
        tile = img[:, i * 640:(i + 1) * 640]
        if tile.shape[1] < 640:
            pad = np.zeros((H, 640, 4), np.uint8)
            pad[:, :tile.shape[1]] = tile
            tile = pad
        name = f"kit_ground_{i:02d}.png"
        Image.fromarray(np.ascontiguousarray(tile), "RGBA").save(os.path.join(OUT_DIR, name))
        pieces.append({"id": f"ground_{i:02d}", "path": f"res://art/arenas/training56/{name}", "x": i * 640, "y": fy - TOP, "z": -10})
    old = {}
    if os.path.exists(DATA):
        old = json.load(open(DATA, encoding="utf-8"))
    keep = [p for p in old.get("pieces", []) if not str(p.get("id", "")).startswith("ground_")]
    lines = [json.dumps(p) for p in pieces + keep]
    about = ("Run 56 lane P: the Mill Yard's play-layer kit (R56Kit, a node in lane T's training56.tscn; F2 WORLD > R56 TUTORIAL). ONE piece per line: "
             "move one = edit its x / y, cut one = delete its line. ground_NN: baked by tools/r56p/millyard_kit.py from the space's room_w %d, floor_y %d, gaps %s." % (rw, fy, gaps))
    with open(DATA, "w", encoding="utf-8", newline="\n") as f:
        f.write('{\n"_about": %s,\n"pieces": [\n%s\n]\n}\n' % (json.dumps(about), ",\n".join(lines)))
    print(f"R56P millyard kit: room_w {rw} floor_y {fy} gaps {gaps} -> {n} ground pictures in {OUT_DIR}; {DATA}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
