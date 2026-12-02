"""Run 27 lane W, the home take A2: a cross-section of a poor cottage at the hero's scale (48 px).

  python tools/r27/w_home2.py

A low room (walk line 320, ceiling beam 200), the loft above it under the rafters and the thatch cut in section along the gable (the dusk sky
and a few stars in the two top corners), the props small and many (a cot, a window at dusk, a cold hearth, a ladder, a cupboard, the table
with the lamp, a water barrel, the door). One light: the lamp. Its light is baked on the faces that see it: the wall of its bay (the post
stops it), the table top, 1 px rims on the faces turned to it, the floor in front; the next bay gets a dim share. No Light2D, no halo.
"""
from __future__ import annotations

import json

import numpy as np
from PIL import Image

from w_kit import (as_array, canvas, fill, lamp_light, load_gen, mask_of, no_gold, paste, rgb, rim_light, rng, save, shadow_mask,
                   stones, to_image, value_noise)
from w_spaces import FLOOR, OUT, item, manifest


def prop(name: str, douse: bool = False) -> Image.Image:
    """A small generated prop with its pale ground-shadow ellipse dropped (a grey blot on a wooden floor); `douse` turns a fire to ash."""
    im = load_gen(name, None, True)
    a = np.asarray(im).astype(np.float32).copy()
    f = a[..., :3]
    mx = f.max(axis=2)
    mn = f.min(axis=2)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1), 0)
    h = a.shape[0]
    low = np.zeros(a.shape[:2], dtype=bool)
    low[h - 5:] = True
    a[low & (sat < 0.16) & (mx > 120), 3] = 0
    if douse:
        fire = (f[..., 0] > 150) & (f[..., 0] > f[..., 2] + 50) & (a[..., 3] > 0)
        lum = f.mean(axis=2)
        f[fire] = np.stack([lum[fire] * 0.3 + 26] * 3, axis=1) * np.array([1.0, 0.96, 1.08])
    out = to_image(a)
    bb = out.getbbox()
    return out.crop(bb) if bb else out


def build() -> None:
    W, H = 640, 360
    BEAM = 200
    xs = np.arange(W)
    ys = np.arange(H)
    c = canvas(W, H)
    occ = np.zeros((H, W), dtype=bool)
    # the back wall of the room: plaster over fieldstone, a stone base course
    n1 = value_noise(W, H, 19, 31)
    n2 = value_noise(W, H, 5, 32)
    c[:, :, :3] = rgb("2a2434")[None, None, :] + ((n1 * 0.7 + n2 * 0.3) - 0.5)[..., None] * np.array([14, 12, 16], dtype=np.float32)
    c[:, :, 3] = 255
    sid, mortar, rim = stones(W, H, 10, 33, 0.55)
    tone = rng(34).random(sid.max() + 1).astype(np.float32)
    st = rgb("26222f")[None, None, :] + (tone[sid] - 0.5)[..., None] * np.array([12, 10, 14], dtype=np.float32)
    st[mortar] = rgb("141019")
    st[rim] = st[rim] + np.array([12, 10, 12], dtype=np.float32)
    patch = (value_noise(W, H, 23, 35) > 0.7) & (ys[:, None] > BEAM)
    base = np.zeros((H, W), dtype=bool)
    base[FLOOR - 22:FLOOR] = True
    sm = patch | base
    c[sm, :3] = st[sm]
    r = rng(36)
    for _ in range(14):
        x, y = int(r.integers(30, W - 30)), int(r.integers(BEAM + 12, FLOOR - 30))
        for _k in range(int(r.integers(5, 14))):
            if 0 <= x < W and 0 <= y < H and not sm[y, x]:
                c[y, x, :3] = rgb("1e1826")
            x += int(r.integers(-1, 2))
            y += 1
    # the loft: a dark attic under the rafters
    fill(c, 0, 0, W, BEAM, rgb("15111b"))
    an = value_noise(W, BEAM, 9, 37)
    c[:BEAM, :, :3] += ((an - 0.5) * 8)[..., None]
    # the roof: thatch cut in section along the gable; above it the dusk sky in the two top corners
    ridge_y, eave_y = 8, 132
    roof_y = (ridge_y + (eave_y - ridge_y) * np.abs(xs - 320) / 320.0).astype(int)
    tn = value_noise(W, 16, 2, 38)
    for x in range(W):
        ry = int(roof_y[x])
        for y in range(0, max(0, ry - 12)):  # the sky: violet above, a little rose low (bands, edge to edge of each corner)
            k = y / 132.0
            c[y, x, :3] = rgb("2e2742") * (1 - k) + rgb("5a3a5a") * k
        for k in range(12):
            y = ry - 12 + k
            if 0 <= y < H:
                v = 0.55 + 0.45 * tn[k, x] + (0.2 if (x + k * 3) % 5 == 0 else 0.0)
                c[y, x, :3] = rgb("4a3a2a") * (0.5 + 0.45 * v) * (1.0 if k < 3 else 0.82)
        for k in range(12, 16):
            y = ry - 12 + k
            if 0 <= y < H:
                c[y, x, :3] = rgb("241a18")
    for (sx, sy) in ((40, 20), (92, 46), (150, 12), (520, 30), (588, 14), (610, 64), (470, 8), (22, 70)):
        if sy < roof_y[sx] - 14:
            c[sy, sx, :3] = rgb("b5b4d0")
    for x0 in range(52, W - 20, 88):  # rafters
        for x in range(x0, x0 + 6):
            c[roof_y[x] + 4:BEAM, x, :3] = rgb("221a1c")
        fill(c, x0, BEAM - 70, x0 + 1, BEAM, rgb("2e2224"))
    fill(c, 0, 132, W, 140, rgb("2a1f1f"))  # the collar beam
    fill(c, 0, 132, W, 133, rgb("3d2d2a"))
    for x in range(W):  # re-cut the roof over the beams so nothing pokes above it
        ry = int(roof_y[x])
        if ry + 4 > 132:
            c[132:min(140, ry + 4), x, :3] = c[min(H - 1, ry + 6), x, :3]
    # the loft floor (the room's ceiling): planks in section + the main beam
    fill(c, 0, BEAM - 12, W, BEAM, rgb("3b2a26"))
    fill(c, 0, BEAM - 12, W, BEAM - 11, rgb("54403a"))
    for x in range(0, W, 23):
        fill(c, x, BEAM - 11, x + 1, BEAM - 4, rgb("2a1d1a"))
    fill(c, 0, BEAM - 4, W, BEAM, rgb("2a1d1a"))
    fill(c, 0, BEAM - 1, W, BEAM, rgb("140e10"))
    loft = prop("home2_loft")
    paste(c, loft, 44, BEAM - 12 - loft.size[1])
    paste(c, to_image(as_array(loft)[:, ::-1]), 470, BEAM - 12 - loft.size[1])
    # posts
    for px in (14, 392, 618):
        fill(c, px, BEAM, px + 10, FLOOR, rgb("34251f"))
        fill(c, px, BEAM, px + 1, FLOOR, rgb("4a362e"))
        fill(c, px + 9, BEAM, px + 10, FLOOR, rgb("1a1214"))
    # the floor: planks, then the foundation under it
    fill(c, 0, FLOOR, W, FLOOR + 10, rgb("2e211e"))
    fill(c, 0, FLOOR, W, FLOOR + 1, rgb("4a3530"))
    for x in range(0, W, 31):
        fill(c, x, FLOOR + 1, x + 1, FLOOR + 10, rgb("1a1214"))
    fill(c, 0, FLOOR + 9, W, FLOOR + 10, rgb("140e10"))
    fsid, fm, fr = stones(W, H - FLOOR - 10, 9, 39, 0.6)
    ft = rng(40).random(fsid.max() + 1).astype(np.float32)
    fd = rgb("1c1822")[None, None, :] + (ft[fsid] - 0.5)[..., None] * np.array([10, 8, 12], dtype=np.float32)
    fd[fm] = rgb("0e0b12")
    fd[fr] += 8
    c[FLOOR + 10:, :, :3] = fd
    items: list[dict] = []
    placed: dict = {}

    def put(name: str, im: Image.Image, x: int, rule: str, y: int | None = None, occl: bool = False) -> None:
        y0 = FLOOR - im.size[1] if y is None else y
        paste(c, im, x, y0)
        placed[name] = (x, y0, im)
        items.append(item(name, "gen:home2_" + name, rule, [x, y0, im.size[0], im.size[1]]))
        if occl:
            occ[y0:y0 + im.size[1], x:x + im.size[0]] |= mask_of(im)

    put("cot", prop("home2_cot"), 36, "furniture")
    put("window", prop("home2_window"), 148, "window", 230)
    put("hearth", prop("home2_hearth", True), 204, "furniture")
    for x in (292, 306):  # a ladder up to the loft
        fill(c, x, BEAM - 12, x + 2, FLOOR, rgb("3d2c24"))
        fill(c, x, BEAM - 12, x + 1, FLOOR, rgb("54403a"))
    for y in range(BEAM - 6, FLOOR, 12):
        fill(c, 292, y, 308, y + 2, rgb("3d2c24"))
        fill(c, 292, y, 308, y + 1, rgb("54403a"))
    items.append(item("ladder", "code:ladder", "structure", [292, BEAM - 12, 16, FLOOR - BEAM + 12], cls="structure"))
    put("cupboard", prop("home2_cupboard"), 328, "furniture")
    tab = prop("home2_table")
    put("table", tab, 418, "furniture", occl=True)
    put("barrel", prop("home2_barrel"), 502, "furniture")
    put("door", prop("home2_door"), 566, "door")
    # the lamp on the table's board (a small iron lamp, 7 x 11)
    tm = mask_of(tab)
    board = int(np.argmax(tm.sum(axis=1) > tab.size[0] * 0.7))
    top = FLOOR - tab.size[1] + board
    lx = 418 + tab.size[0] - 14
    LAMP = ["..oo...", ".o..o..", "..oo...", ".mmmm..", ".gGGg..", ".gG.g..", ".gGGg..", "mmmmmm.", ".hhhh..", "ihhhhi.", "iiiiii."]
    cols = {"o": "2e2427", "m": "3a2e30", "g": "4a3a3a", "G": "7a5a50", "h": "5a4440", "i": "1c1418"}
    lh = len(LAMP)
    flame_x, flame_y = lx + 3, top - lh + 5
    items.append(item("lamp_1", "code:lamp", "lamp", [lx, top - lh, 7, lh]))
    seen = shadow_mask(occ, flame_x, flame_y, 48)
    seen[FLOOR:FLOOR + 10] = True
    room = np.zeros((H, W), dtype=bool)
    room[BEAM - 1:FLOOR + 10] = True
    bay = room & (xs[None, :] >= 402)
    lamp_light(c, flame_x, flame_y, 150.0, rgb("ff7a3a"), 0.85, seen & bay, None, None, 0)
    lamp_light(c, flame_x, flame_y, 200.0, rgb("ff7a3a"), 0.3, seen & room & ~bay, None, None, 0)
    props = np.zeros((H, W), dtype=bool)
    for _nm, (px0, py0, im) in placed.items():
        props[py0:py0 + im.size[1], px0:px0 + im.size[0]] |= mask_of(im)
    props[:, 392:402] |= room[:, 392:402]
    rim_light(c, props, flame_x, flame_y, rgb("ff9a5c"), 1.0, 180.0, seen)
    for ry, row in enumerate(LAMP):
        for rx, ch in enumerate(row):
            if ch in cols:
                fill(c, lx + rx, top - lh + ry, lx + rx + 1, top - lh + ry + 1, rgb(cols[ch]))
    wl = np.clip(1.0 - np.hypot(xs[None, :] - 170, (ys[:, None] - 252) * 1.3) / 150.0, 0, 1) * room
    c[..., :3] += (wl ** 1.5)[..., None] * np.array([10, 8, 22], dtype=np.float32)
    no_gold(c)
    e = canvas(W, H)
    for ry, row in enumerate(LAMP):
        for rx, ch in enumerate(row):
            if ch == "G":
                fill(e, lx + rx, top - lh + ry, lx + rx + 1, top - lh + ry + 1, rgb("a8583a"))
                fill(c, lx + rx, top - lh + ry, lx + rx + 1, top - lh + ry + 1, rgb("a8583a"))
    for oy, col in ((-1, "ff9a5c"), (0, "fff0d8"), (1, "ffb27a")):
        fill(e, flame_x, flame_y + oy, flame_x + 1, flame_y + oy + 1, rgb(col))
        fill(c, flame_x, flame_y + oy, flame_x + 1, flame_y + oy + 1, rgb(col))
    no_gold(e)
    sp = OUT / "home"
    save(c, sp / "play.png")
    save(e, sp / "play_emit.png")
    m = manifest("home", 640, items, False, made="tools/r27/w_home2.py (Run 27 lane W, take A2)")
    m["lamp"] = {"at": [flame_x, flame_y], "note": "the one source; light baked on the faces that see it (no Light2D, no halo)"}
    (sp / "props.json").write_text(json.dumps(m, indent=1))
    print("home2: lamp flame at", flame_x, flame_y)


if __name__ == "__main__":
    build()
