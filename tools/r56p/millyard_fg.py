#!/usr/bin/env python3
"""Run 56 lane P (REBUILD.md): the Mill Yard's kit pieces and foreground, cut from the kept PixelLab candidates and LAID BY A RULE along lane T's
zones (training56.tscn `Zones/Z..`: x, x1, what) into data/world_r56/polish/story/training56.json (after the ground lines of millyard_kit.py).
  python tools/r56p/millyard_fg.py [--scene <training56.tscn>]
The pieces (art/arenas/training56/kit_* behind the walk line, fg_* in front; alpha 0/255, colours only from the kept candidates' own palette
(MILLYARD_STYLE ramps), the teal one step down (the lead, 17:22)):
  kit_gate   the open field gate at the town's edge (P08a 3), x 0, behind;
  kit_rail   the tally rail (P07 1), in Y1's zone behind the crates (Seren's line names it);
  kit_weir   the broken weir with the water spilling through (P08b 1), at the walk out's end;
  kit_tuft_* tufts with stones (P05), behind the walk line: rests and the gate only, base 4 px under the path's top (hidden by the ground);
  kit_reed_* reeds + grey ferns (P06 1, 2, 7, 9, 15, teal one step down), behind: beside the channels (>= 40 px from a lip) and at the weir;
  (nothing in front: lane B's fg band is the one foreground system.)
The rule: no piece twice within 640 px; nothing within 48 px of a lesson's plant / take-off / landing (channels' lips, crates, hay, rigs);
back pieces in rests at most 3 per rest, at least 120 px apart; front pieces at most 1 per rest, never in a lesson zone."""
from __future__ import annotations

import json
import os
import re
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
RAW = os.path.join(ROOT, "tools", "r56p", "src")  # the kept candidates (a .gdignore folder: never imported, never lost by a sparse merge)
OUT = os.path.join(ROOT, "art", "arenas", "training56")
DATA = os.path.join(ROOT, "data", "world_r56", "polish", "story", "training56.json")
T_SCENE = "C:/Users/gaige/calamity-demo-3-r56t/rooms/story/spaces/training56.tscn"
FY = 320
TEAL_DOWN = {(0x3b, 0x66, 0x6a): (0x2c, 0x54, 0x5b), (0x2c, 0x54, 0x5b): (0x21, 0x43, 0x4d)}
SIL = [(0x0b, 0x09, 0x12), (0x17, 0x12, 0x2b), (0x22, 0x1a, 0x3d)]
SIL_RIM = (0x77, 0x4a, 0x78)


def cut(src: str, teal_down: bool = False) -> Image.Image:
    a = np.array(Image.open(src).convert("RGBA"))
    a[..., 3] = np.where(a[..., 3] > 127, 255, 0)
    if teal_down:
        for k, v in TEAL_DOWN.items():
            m = (a[..., 0] == k[0]) & (a[..., 1] == k[1]) & (a[..., 2] == k[2])
            a[m, :3] = v
    ys, xs = np.nonzero(a[..., 3])
    return Image.fromarray(a[ys.min():ys.max() + 1, xs.min():xs.max() + 1], "RGBA")


def silhouette(im: Image.Image) -> Image.Image:
    a = np.array(im)
    op = a[..., 3] > 0
    L = 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]
    out = np.zeros_like(a)
    idx = np.clip((L / 60.0).astype(np.int32), 0, 2)
    pal = np.array(SIL, np.uint8)
    out[..., :3] = pal[idx]
    out[..., 3] = np.where(op, 255, 0)
    # the lit left tips: an opaque pixel whose left neighbour is empty, in the top third
    h = a.shape[0]
    left_empty = np.zeros_like(op)
    left_empty[:, 1:] = ~op[:, :-1]
    left_empty[:, 0] = True
    rim = op & left_empty & (np.arange(h)[:, None] < h // 3)
    out[rim, :3] = SIL_RIM
    return Image.fromarray(out, "RGBA")


def zones(scene: str):
    s = open(scene, encoding="utf-8").read()
    zs = []
    for m in re.finditer(r'\[node name="(Z\d+)" type="Marker2D" parent="Zones"\]\s*position = Vector2\(([-\d.]+), [-\d.]+\)\s*metadata/x1 = ([-\d.]+)\s*metadata/what = "([^"]*)"', s):
        zs.append((m.group(1), int(float(m.group(2))), int(float(m.group(3))), m.group(4)))
    gaps = []
    gm = re.search(r"floor_gaps = Array\[Vector2\]\(\[(.*?)\]\)", s)
    if gm:
        gaps = [(int(float(a)), int(float(b))) for a, b in re.findall(r"Vector2\(([-\d.]+), ([-\d.]+)\)", gm.group(1))]
    keep_out = []  # (x0, x1): lesson things (crates, hay, rigs, the post, the sack, gates, plants)
    for m in re.finditer(r'\[node name="([^"]+)" type="Node2D" parent="\."\]\s*position = Vector2\(([-\d.]+), ([-\d.]+)\)', s):
        x = int(float(m.group(2)))
        keep_out.append((x - 48, x + 48))
    for m in re.finditer(r"metadata/plant = Vector2\(([-\d.]+), [-\d.]+\)", s):
        x = int(float(m.group(1)))
        keep_out.append((x - 48, x + 48))
    for g0, g1 in gaps:
        keep_out.append((g0 - 48, g1 + 48))
    wm = re.search(r'\[node name="WeirWater"[^\]]*\]\s*(?:[^\[]*?)offset_left = ([-\d.]+)', s)
    keep_out.append((int(float(wm.group(1))) - 24 if wm else 6756, 100000))  # the weir's open water: no tuft on it
    return zs, gaps, keep_out


def free(x0: int, x1: int, keep_out) -> bool:
    return all(x1 <= a or x0 >= b for a, b in keep_out)


def main() -> int:
    a = sys.argv[1:]
    scene = a[a.index("--scene") + 1] if "--scene" in a else T_SCENE
    zs, gaps, keep_out = zones(scene)
    os.makedirs(OUT, exist_ok=True)
    made = {}

    def save(name: str, im: Image.Image) -> str:
        im.save(os.path.join(OUT, name + ".png"))
        made[name] = im.size
        return "res://art/arenas/training56/%s.png" % name

    p_gate = save("kit_gate", cut(os.path.join(RAW, "p08a", "p08a_3.png")))
    p_rail = save("kit_rail", cut(os.path.join(RAW, "p07", "p07_1.png")))
    clutter = [save("kit_clutter_%02d" % i, cut(os.path.join(RAW, "p09", "p09_%02d.png" % i))) for i in (1, 2, 3, 4, 10, 11, 14, 15)]
    rot = [save("kit_rot_%02d" % i, cut(os.path.join(RAW, "p10", "p10_%02d.png" % i))) for i in (0, 2, 6, 7, 10)]
    tufts = [save("kit_tuft_%02d" % i, cut(os.path.join(RAW, "p05", "p05_%02d.png" % i), True)) for i in (0, 1, 2, 3, 5, 8, 10, 13)]
    reeds = [save("kit_reed_%02d" % i, cut(os.path.join(RAW, "p06", "p06_%02d.png" % i), True)) for i in (1, 2, 7, 9, 15)]
    size = lambda p: made[p.split("/")[-1][:-4]]  # noqa: E731
    pieces = []
    last_used: dict[str, int] = {}

    taken: list = []  # (x0, x1) of every back piece: no two overlap

    def place(pid: str, path: str, x: int, y: int, z: int, flip: bool = False) -> None:
        pieces.append({"id": pid, "path": path, "x": int(x), "y": int(y), "z": z, **({"flip": True} if flip else {})})
        last_used[path] = int(x)
        taken.append((int(x), int(x) + made[path.split("/")[-1][:-4]][0]))

    def unused_near(path: str, x: int) -> bool:
        return path not in last_used or abs(last_used[path] - x) >= 640

    # the landmarks: the gate at the town's edge, the tally rail in Y1, the weir at the end
    gw, gh = size(p_gate)
    place("gate", p_gate, 196, FY - gh + 3, -11)  # past lane B's mill and its wheel (x 0-190 in the near band), before the rail: the way in
    rz = next((z for z in zs if "tally" in z[3]), None)
    if rz:
        rw, rh = size(p_rail)
        place("rail", p_rail, rz[1] - 8, FY - rh + 3, -11)  # clear of lane A's crates (the first at 432): the readers, round 2
    wz = next((z for z in zs if "weir" in z[3]), None)
    # the weir is lane B's (its near band paints it with the spilling water): no second weir here
    # behind the walk line: tufts in the rests and at the gate; reeds beside the channels and at the weir
    rng = np.random.default_rng(5658)
    teal_out = [(3520, 5480)]  # the attack act's try screens: no teal tuft or reed there (the lead, 17:55); clutter and the grey rot may stand
    ti = 0
    for z in zs:
        rest = z[3].startswith("rest") or "walk out" in z[3] or "mill" in z[3]
        if not rest:
            continue
        n, x = 0, z[1] + int(rng.integers(30, 90))
        while x < z[2] - 60 and n < 2:  # at most two tufts a rest: with the clutter and the rot, never a row of the same
            path = tufts[ti % len(tufts)]
            w, h = size(path)
            if free(x, x + w, keep_out + taken + teal_out) and unused_near(path, x):
                place("tuft_%d" % len(pieces), path, x, FY - h + 4, -11, bool(rng.random() < 0.5))
                n += 1
                ti += 1
                x += w + int(rng.integers(120, 220))
            else:
                ti += 1
                x += 40
    # reeds: in the rests that border the channels' lessons (never inside a TRY zone or the ring: the readers, round 2), and at the weir
    TRY = [(320, 680), (1000, 1360), (1680, 2100), (2400, 2880), (3520, 3840), (4160, 4480), (5120, 5480), (5800, 6320)]
    ri = 0
    for t0, t1 in [TRY[1], TRY[3]]:
        for x in (t0 - 70, t1 + 20):
            path = reeds[ri % len(reeds)]
            w, h = size(path)
            if unused_near(path, x) and free(x, x + w, keep_out + TRY + taken):
                place("reed_%d" % len(pieces), path, x, FY - h + 4, -11, ri % 2 == 1)
            ri += 1
    if wz:
        for k, x in enumerate((wz[2] - 210, wz[2] - 150)):
            path = reeds[(ri + k) % len(reeds)]
            w, h = size(path)
            place("reed_%d" % len(pieces), path, x, FY - h + 4, -11, k == 1)
    # the yard's own story at its back edge: one piece of old clutter per rest (a wheel, a bucket, a rope, a timber pile: the drill yard
    # left to the weather), and the rot showing quietly in the second half (grey ferns, a dead root knot), never on a lesson screen
    ci, oi = 0, 0
    for z in zs:
        if not (z[3].startswith("rest") or "walk out" in z[3]):
            continue
        for kind in ("clutter", "rot"):
            if kind == "rot" and z[1] < 3400:
                continue
            pool = clutter if kind == "clutter" else rot
            k = ci if kind == "clutter" else oi
            order = [pool[(k + t) % len(pool)] for t in range(len(pool))]
            order = [q for q in order if q not in last_used] + [q for q in order if q in last_used]  # every piece once before any twice (B, 19:36)
            if "walk out" in z[3]:
                order.sort(key=lambda q: (q in last_used, size(q)[1]))  # the arrival: the lowest unused piece
            for tries in range(min(36, 3 * len(order))):
                path = order[tries // 3]  # each candidate gets three places to try before the next
                w, h = size(path)
                x = z[1] + int(rng.integers(40, max(41, z[2] - z[1] - w - 40)))
                if free(x - 16, x + w + 16, keep_out + taken) and unused_near(path, x):
                    place("%s_%d" % (kind, len(pieces)), path, x, FY - h + 3, -11, bool(rng.random() < 0.5))
                    break
            if kind == "clutter":
                ci += 1
            else:
                oi += 1
    # nothing in front: lane B's fg band (5/4, y 326-360) is the yard's one foreground system (B, 17:37)
    old = json.load(open(DATA, encoding="utf-8")) if os.path.exists(DATA) else {"pieces": []}
    ground = [p for p in old.get("pieces", []) if str(p.get("id", "")).startswith("ground_")]
    about = old.get("_about", "")
    lines = [json.dumps(p) for p in ground + pieces]
    with open(DATA, "w", encoding="utf-8", newline="\n") as f:
        f.write('{\n"_about": %s,\n"pieces": [\n%s\n]\n}\n' % (json.dumps(about), ",\n".join(lines)))
    print(f"R56P millyard fg: {len(pieces)} pieces ({len(zs)} zones, {len(gaps)} channels, {len(keep_out)} keep-outs) -> {DATA}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
