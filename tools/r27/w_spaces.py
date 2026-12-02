"""Run 27 lane W: the story spaces' pictures and manifests (art/arenas/<home|street|cliff>/).

  python tools/r27/w_spaces.py [home|street|cliff|all] [--take=<tag>]

Writes <layer>.png (+ <layer>_emit.png: the painted sources that glow) and props.json (the Run 26 manifest format the detectors read).
Props come from PixelLab text-only generations (art/wip/r27w/gen/, docs/pixellab_log_r27_w.md); the architecture is drawn here.
"""
from __future__ import annotations

import json
import sys

import numpy as np

from w_kit import (GEN, ember, as_array, key_corner, night_grass, to_image)
from PIL import Image
from w_kit import (ROOT, canvas, fill, grade, lamp_light, rim_light, load_gen, mask_of, no_gold, paste, rgb, save, shadow_mask, stones,
                   value_noise, rng)

OUT = ROOT / "art" / "arenas"
FLOOR = 320


def manifest(space: str, room_w: int, items: list[dict], sky: bool, plates: dict | None = None, made: str = "", floor_y: int = FLOOR) -> dict:
    return {"room": space, "made_by": made or f"tools/r27/w_spaces.py {space} (Run 27 lane W)", "room_w": room_w, "floor_y": floor_y,
            "plates": plates or {}, "sky": sky,
            "parallax": "plate pixel p is on screen at world x = p + L * (1 - (plate_w - 640) / (room_w - 640)), L = the camera's left edge",
            "items": items}


def item(id_: str, piece: str, rule: str, rect: list[int], layer: str = "play", cls: str = "prop") -> dict:
    return {"id": id_, "piece": piece, "class": cls, "rule": rule, "layer": layer, "rect": [int(v) for v in rect]}


# ------------------------------------------------------------------------------------------------------------------------------ home
def home() -> None:
    W, H = 640, 360
    c = canvas(W, H)
    occ = np.zeros((H, W), dtype=bool)  # what casts a shadow on the wall
    gain = np.ones((H, W), dtype=np.float32)
    # the back wall: lime plaster over fieldstone, blotched; a stone base course
    n1 = value_noise(W, H, 23, 1)
    n2 = value_noise(W, H, 7, 2)
    pl = rgb("2c2638")
    wall = pl[None, None, :] + ((n1 * 0.7 + n2 * 0.3) - 0.5)[..., None] * np.array([16, 14, 18], dtype=np.float32)
    c[:, :, :3] = wall
    c[:, :, 3] = 255
    # plaster fallen away in patches: the stones behind
    sid, mortar, rim = stones(W, H, 13, 3, 0.55)
    tone = rng(4).random(sid.max() + 1).astype(np.float32)
    st = rgb("2c2836")[None, None, :] + (tone[sid] - 0.5)[..., None] * np.array([12, 10, 14], dtype=np.float32)
    st[mortar] = rgb("17131e")
    st[rim] = st[rim] + np.array([14, 12, 14], dtype=np.float32)
    patch = value_noise(W, H, 29, 5) > 0.74
    base = np.zeros((H, W), dtype=bool)
    base[262:FLOOR] = True  # the stone base course along the floor
    sm = patch | base
    c[sm, :3] = st[sm]
    # plaster edge round the patches: a 1 px lighter lip on top, a dark one under
    lip = sm & ~np.roll(sm, 1, axis=0)
    c[np.roll(lip, -1, axis=0) & ~sm, :3] += 10
    # cracks: short random walks
    r = rng(6)
    for _ in range(26):
        x, y = int(r.integers(20, W - 20)), int(r.integers(60, 250))
        for _k in range(int(r.integers(6, 22))):
            if 0 <= x < W and 0 <= y < H and not sm[y, x]:
                c[y, x, :3] = rgb("221c2a")
            x += int(r.integers(-1, 2))
            y += 1
    # ceiling: dark boards and two rafters; the wall plate beam
    fill(c, 0, 0, W, 30, rgb("1a1420"))
    for x in range(0, W, 9):
        fill(c, x, 0, x + 1, 30, rgb("120e16"))
    fill(c, 0, 30, W, 44, rgb("3b2a26"))
    fill(c, 0, 30, W, 31, rgb("54403a"))
    fill(c, 0, 43, W, 44, rgb("1c1418"))
    gr = value_noise(W, 14, 3, 7)
    c[30:44, :, :3] += ((gr - 0.5) * 14)[..., None]
    # timber posts
    for px in (14, 226, 372, 612):
        fill(c, px, 44, px + 14, FLOOR, rgb("34251f"))
        fill(c, px, 44, px + 1, FLOOR, rgb("4a362e"))
        fill(c, px + 13, 44, px + 14, FLOOR, rgb("1a1214"))
        g = value_noise(14, FLOOR - 44, 3, px)
        c[44:FLOOR, px:px + 14, :3] += ((g - 0.5) * 12)[..., None]
        for y in range(52, FLOOR, 37):
            c[y, px + 3:px + 10, :3] = rgb("261a18")
        occ[44:FLOOR, px:px + 14] = False  # in the wall plane: the lamp in front lights past it
    # the floor: planks, the walk line lit
    fill(c, 0, FLOOR, W, H, rgb("2a1e1c"))
    fill(c, 0, FLOOR, W, FLOOR + 2, rgb("4a3530"))
    fill(c, 0, FLOOR + 2, W, FLOOR + 3, rgb("1a1214"))
    for y in range(FLOOR + 3, H, 7):
        fill(c, 0, y, W, y + 1, rgb("1a1214"))
    rr = rng(8)
    for y in range(FLOOR + 3, H, 7):
        for x in rr.integers(0, W, 7):
            fill(c, int(x), y, int(x) + 1, y + 7, rgb("1a1214"))
    fg = value_noise(W, H - FLOOR, 5, 9)
    c[FLOOR:, :, :3] += ((fg - 0.5) * 10)[..., None]
    # props (PixelLab, text-only), bottoms on the walk line
    items: list[dict] = []
    placed: dict = {}
    cot = load_gen("home_cot")
    cw, ch = cot.size
    cx = 40
    paste(c, cot, cx, FLOOR - ch)
    placed["cot"] = (cx, FLOOR - ch, cot)
    items.append(item("cot_1", "gen:home_cot", "furniture", [cx, FLOOR - ch, cw, ch]))
    win = load_gen("home_window")
    wx, wy = 250, 120
    paste(c, win, wx, wy)
    items.append(item("window_1", "gen:home_window", "window", [wx, wy, win.size[0], win.size[1]]))
    shelf = load_gen("home_shelf")
    sx, sy = 66, 150
    paste(c, shelf, sx, sy)
    placed["shelf"] = (sx, sy, shelf)
    occ[sy:sy + shelf.size[1], sx:sx + shelf.size[0]] |= mask_of(shelf)
    items.append(item("shelf_1", "gen:home_shelf", "window", [sx, sy, shelf.size[0], shelf.size[1]]))  # wall-mounted (a hanging rule)
    tab = load_gen("home_table")
    tw, th = tab.size
    tx = 404
    paste(c, tab, tx, FLOOR - th)
    placed["table"] = (tx, FLOOR - th, tab)
    tm = mask_of(tab)
    board = int(np.argmax(tm.sum(axis=1) > tw * 0.8))
    tmb = tm.copy()
    tmb[:board + 1] = False  # the board and legs cast the shadow; the cups on it do not
    occ[FLOOR - th:FLOOR, tx:tx + tw] |= tmb
    props = np.zeros((H, W), dtype=bool)
    items.append(item("table_1", "gen:home_table", "furniture", [tx, FLOOR - th, tw, th]))
    door = load_gen("home_door", None, True)
    dw, dh = door.size
    dx = 640 - dw - 6
    paste(c, door, dx, FLOOR - dh)
    placed["door"] = (dx, FLOOR - dh, door)
    items.append(item("door_1", "gen:home_door", "door", [dx, FLOOR - dh, dw, dh]))
    # the lamp: an iron base and a horn-paned chimney on the table's top, its flame the one source
    top = FLOOR - th + int(np.argmax(tm.sum(axis=1) > tw * 0.8))  # the table's board: the first row that spans it
    lx = tx + 46  # between the cups and the bread
    # an iron oil lamp, 11 x 17: foot, oil font, a horn-glass chimney round the flame, a cap and a carrying ring (x from lx, y up from the board)
    LAMP = ["...oo......", "..o..o.....", "...oo......", "..mmmmm....", "..gGGGg....", "..gG.Gg....", "..gG.Gg....", "..gG.Gg....",
            "..gGGGg....", ".mmmmmmm...", ".ihhhhhi...", "iihhhhhii..", ".iiiiiii...", "..iiiii....", ".iiiiiiii..", "iiiiiiiiii."]
    cols = {"o": "2e2427", "m": "3a2e30", "g": "4a3a3a", "G": "7a5a50", "h": "5a4440", "i": "1c1418"}
    lh = len(LAMP)
    flame_y = top - lh + 7  # the flame's foot inside the chimney
    lx -= 0
    items.append(item("lamp_1", "code:lamp", "lamp", [lx, top - lh, 11, lh]))
    # light: the lamp lights what sees it (stepped, shadowed); the window's dusk a cool lift on the left half
    seen = shadow_mask(occ, lx + 4.5, flame_y, 56)
    seen[FLOOR:] = True  # the floor in front of the table is in the lamp's view
    dith = np.where(sm, tone[sid], 0.25 + 0.6 * value_noise(W, H, 4, 11))
    lamp_light(c, lx + 4.5, flame_y, 300.0, rgb("ff7a3a"), 0.9, seen, gain, dith, 0)
    for nm, (px0, py0, im) in placed.items():
        props[py0:py0 + im.size[1], px0:px0 + im.size[0]] |= mask_of(im)
    rim_light(c, props, lx + 4.5, flame_y, rgb("ff9a5c"), 1.0, 200.0, seen)
    for ry, row in enumerate(LAMP):  # the lamp itself after the light: its iron stays dark round the flame
        for rx, ch in enumerate(row):
            if ch in cols:
                fill(c, lx + rx, top - lh + ry, lx + rx + 1, top - lh + ry + 1, rgb(cols[ch]))
    left = np.clip(1.0 - np.abs(np.arange(W) - 300) / 260.0, 0, 1)[None, :] * np.clip((np.arange(H)[:, None] - 100) / 220.0, 0, 1)
    cool = np.floor(left * 4) / 4
    c[..., :3] += cool[..., None] * np.array([6, 6, 16], dtype=np.float32)
    # under the table: its own shadow on the floor (the lamp is above it)
    below = (np.arange(W) >= tx + 6) & (np.arange(W) < tx + tw - 6)
    c[FLOOR:FLOOR + 3, below, :3] *= 0.55
    no_gold(c)
    # the emissive layer: the flame and the lamp's horn panes, the window glass
    e = canvas(W, H)
    fl = [(4, -3, "ff9a5c"), (4, -2, "ffb27a"), (4, -1, "fff0d8"), (4, 0, "ffd2a8"), (3, 0, "ff7a4a"), (5, 0, "ff7a4a"), (4, 1, "ff9a5c")]
    for ry, row in enumerate(LAMP):  # the horn panes glow with the flame behind them
        for rx, ch in enumerate(row):
            if ch == "G":
                fill(e, lx + rx, top - lh + ry, lx + rx + 1, top - lh + ry + 1, rgb("a8583a"))
                fill(c, lx + rx, top - lh + ry, lx + rx + 1, top - lh + ry + 1, rgb("a8583a"))
    for ox, oy, col in fl:
        fill(e, lx + ox, flame_y + oy, lx + ox + 1, flame_y + oy + 1, rgb(col))
        fill(c, lx + ox, flame_y + oy, lx + ox + 1, flame_y + oy + 1, rgb(col))
    no_gold(e)
    sp = OUT / "home"
    save(c, sp / "play.png")
    save(e, sp / "play_emit.png")
    m = manifest("home", 640, items, False)
    m["lamp"] = {"at": [lx + 4, flame_y], "note": "the one source: its light is baked on the faces that see it (tools/r27/w_kit.lamp_light)"}
    (sp / "props.json").write_text(json.dumps(m, indent=1))
    print("home: lamp at", lx + 4, flame_y)


# ------------------------------------------------------------------------------------------------------------------------------ home B
def home_b() -> None:
    """Take B: one painted interior (PixelLab create_image_pro, text + our own Yard layers as the style image for outline/detail/shading only;
    no mock-up), cropped 1:1 to 640x360 (its 641x360 content). The generator drew a dithered round halo round the lamp (GG_TASTE items 2-3):
    it is replaced by a smooth wash ON the plaster (a blur over plaster pixels only, the core capped under the lit table top), so the light
    lies on the wall and the table and no ring or dot pattern is left."""
    import cv2
    im = Image.open(GEN / "home_pro_a.png").convert("RGB").crop((23, 12, 663, 372))
    a = np.asarray(im).astype(np.float32)
    H, W = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    fx, fy = 502, 200
    d = np.sqrt((xx - fx) ** 2 + (yy - fy) ** 2)
    m = (d < 95) & (yy < 212) & (xx < 546)
    m &= ~((xx >= 493) & (xx <= 513) & (yy >= 180) & (yy <= 214))
    plaster = m & (a.sum(axis=2) > 150)
    w = plaster.astype(np.float32)
    bl = cv2.GaussianBlur(a * w[..., None], (0, 0), 3.0) / (cv2.GaussianBlur(w, (0, 0), 3.0)[..., None] + 1e-4)
    a[plaster] = bl[plaster]
    cap = np.array([170, 104, 82], dtype=np.float32)
    core = plaster & (a.sum(axis=2) > cap.sum())
    a[core] = a[core] * (cap.sum() / a[core].sum(axis=1))[:, None]
    c = np.concatenate([a, np.full((H, W, 1), 255, np.float32)], axis=2)
    no_gold(c)
    e = canvas(W, H)
    src = np.asarray(im).astype(np.float32)
    lamp = (xx >= 495) & (xx <= 510) & (yy >= 184) & (yy <= 210) & (src.sum(axis=2) > 330)
    e[lamp, :3] = src[lamp]
    e[lamp, 3] = 255
    ember(e)
    sp = OUT / "home"
    save(c, sp / "play.png")
    save(e, sp / "play_emit.png")
    items = [item("cot_1", "pro:cot", "furniture", [28, 222, 206, 70]), item("table_1", "pro:table", "furniture", [414, 211, 140, 80]),
             item("window_1", "pro:window", "window", [272, 108, 86, 98]), item("door_1", "pro:door", "door", [576, 96, 64, 220]),
             item("lamp_1", "pro:lamp", "lamp", [494, 180, 18, 32]), item("shelf_1", "pro:shelf", "window", [100, 128, 100, 30]),
             item("herbs_1", "pro:herbs", "banner", [180, 66, 300, 70])]
    m2 = manifest("home", 640, items, False, made="tools/r27/w_spaces.py home_b (Run 27 lane W, take B)", floor_y=296)
    m2["depth_floor"] = "a 3/4 floor plane y 270-322: the cot (feet 292), the table (287) and the door (316) stand on it at their own depth; the walk line 296"
    m2["lamp"] = {"at": [fx, 203], "note": "take B: the generator's halo replaced by a smooth wash on the plaster"}
    (sp / "props.json").write_text(json.dumps(m2, indent=1))
    print("home take B")


# ---------------------------------------------------------------------------------------------------------------------------- street
def street() -> None:
    RW = 800
    FW = 680  # the far plate (slow parallax)
    H = 360
    far = canvas(FW, H)
    sky = Image.open(GEN / "street_skyline.png").convert("RGBA")
    sa = as_array(sky)
    sw, sh = sky.size
    # the sky above the skyline picture: its own top band carried up (bands run edge to edge)
    far[:, :, :3] = sa[0, :, :3].mean(axis=0)
    far[:, :, 3] = 255
    top = 84
    for i, x in enumerate(range(0, FW, sw)):
        piece = sa if i % 2 == 0 else sa[:, ::-1]  # mirrored: the join is seamless
        paste(far, piece, x, top)
    far[top + sh:, :, :3] = sa[-1, :, :3].mean(axis=0)
    # drawn clouds in the upper sky: the opening's own cloud pieces (art/arenas/opening/r21/mid.png), recoloured to the dusk (violet bodies,
    # a rose rim on their lower edge where the low sun catches them), so the sky has shape and the street joins the opening's world
    mid = np.asarray(Image.open(ROOT / "art" / "arenas" / "opening" / "r21" / "mid.png").convert("RGBA")).astype(np.float32)
    # each piece was cut by the opening's screen edge: it is joined to its own mirror at that edge, so no cloud has a straight side
    pieces = [(0, 380, 89, 44, "L"), (0, 623, 130, 71, "L"), (494, 426, 146, 103, "R"), (0, 49, 137, 100, "L")]
    spots = [(40, 8), (250, 34), (430, -30), (590, 54)]
    for (px, py, pw, ph, side), (sx, sy) in zip(pieces, spots):
        cl = mid[py:py + ph, px:px + pw].copy()
        cl = np.concatenate([cl[:, ::-1], cl], axis=1) if side == "L" else np.concatenate([cl, cl[:, ::-1]], axis=1)
        lum = (0.3 * cl[..., 0] + 0.59 * cl[..., 1] + 0.11 * cl[..., 2]) / 255.0
        lo, hi = rgb("33285a"), rgb("6e5288")
        cl[..., :3] = lo + (hi - lo) * np.clip(lum * 1.6, 0, 1)[..., None]
        al = cl[..., 3] > 0
        under = al & ~np.roll(al, -1, axis=0)
        cl[under, :3] = rgb("9a6488")
        paste(far, cl, sx, sy)
    # dusk grade: the town darker and cooler, the sky kept
    grade(far, (0.78, 0.74, 0.9))
    no_gold(far)
    fe = canvas(FW, H)
    # lit windows of the far town glow (their own pixels, from the picture: warm and bright)
    f = far[..., :3]
    warm = (f[..., 0] > 150) & (f[..., 1] > 90) & (f[..., 2] < 120) & (np.arange(H)[:, None] > top + 40)
    fe[warm] = far[warm]
    ember(fe)
    # the mid layer: the next row of houses behind the garden wall (the street's own two house fronts, darkened by distance and the dusk,
    # mirrored and spaced so no two neighbours repeat), their feet hidden behind the wall; some windows still lit
    MW = 740
    mid = canvas(MW, H)
    hav = as_array(load_gen("street_house_a"))
    hbv = as_array(load_gen("street_house_b"))
    row = [(hbv[:, ::-1], -40, 18), (hav, 120, 0), (hbv, 300, 26), (hav[:, ::-1], 440, 8), (hbv[:, ::-1], 600, 20)]
    for arr, x, dy in row:
        h = arr.copy()
        h[..., :3] *= np.array([0.2, 0.18, 0.32], dtype=np.float32)
        h[..., :3] += np.array([16, 12, 40], dtype=np.float32)
        paste(mid, h, x, FLOOR - 24 - h.shape[0] + dy)
    no_gold(mid)
    me = canvas(MW, H)
    f = mid[..., :3]
    wl = (f[..., 0] > 52) & (f[..., 0] > f[..., 2] + 4) & (f[..., 1] > 24) & (mid[..., 3] > 0) & (np.arange(H)[:, None] < FLOOR - 40)
    me[wl] = mid[wl]
    ember(me)
    play = canvas(RW, H)
    items: list[dict] = []
    # the cobbled street (front edge lit by the dusk sky)
    sid, mortar, rim = stones(RW, H - FLOOR, 7, 21, 0.7)
    tone = rng(22).random(sid.max() + 1).astype(np.float32)
    cob = rgb("2e2836")[None, None, :] + (tone[sid] - 0.5)[..., None] * np.array([14, 12, 16], dtype=np.float32)
    cob[mortar] = rgb("15121c")
    cob[rim] = cob[rim] + np.array([22, 18, 26], dtype=np.float32)
    play[FLOOR:, :, :3] = cob
    play[FLOOR:, :, 3] = 255
    fill(play, 0, FLOOR, RW, FLOOR + 1, rgb("6a5a78"))
    # a low garden wall behind the street, between the houses (the town shows over it)
    wsid, wm, wr = stones(RW, 26, 9, 23, 0.6)
    wt = rng(24).random(wsid.max() + 1).astype(np.float32)
    wall = rgb("3a3244")[None, None, :] + (wt[wsid] - 0.5)[..., None] * np.array([16, 14, 18], dtype=np.float32)
    wall[wm] = rgb("1a1622")
    wall[wr] += np.array([14, 12, 18], dtype=np.float32)
    play[FLOOR - 26:FLOOR, :, :3] = wall
    play[FLOOR - 26:FLOOR, :, 3] = 255
    fill(play, 0, FLOOR - 28, RW, FLOOR - 26, rgb("4e4458"))
    items.append(item("wall_1", "code:garden_wall", "structure", [0, FLOOR - 28, RW, 28], cls="structure"))
    ha = load_gen("street_house_a")
    hb = load_gen("street_house_b")
    for nm, im, x in (("house_a", ha, -12), ("house_b", hb, 588)):
        a = as_array(im)
        grade_arr = a.copy()
        grade_arr[..., :3] *= np.array([0.74, 0.7, 0.86], dtype=np.float32)
        if nm == "house_a":  # the hero's home: the lamp inside lights its ground-floor window and its open doorway (a dim interior, not a hole)
            g = grade_arr
            win = (slice(116, 135), slice(21, 40))
            pane = g[win][..., :3].sum(axis=2) < 90
            gw = g[win]
            gw[pane, :3] = rgb("8a3e26")
            gw[pane & (np.arange(19)[:, None] > 10), :3] = rgb("a44a2a")
            g[win] = gw
            door = (slice(114, 151), slice(115, 140))
            gd = g[door]
            hole = gd[..., :3].sum(axis=2) < 60
            yy, xx = np.mgrid[0:37, 0:25]
            inside = np.zeros((37, 25, 3), dtype=np.float32)
            inside[:] = rgb("2a1a18")
            inside[xx > 15] = rgb("4a2a20")  # the lamp-lit wall inside, off to the right
            inside[(xx > 19)] = rgb("6a3826")
            inside[yy > 32] = rgb("3a2420")  # the floor inside
            inside[(yy > 32) & (xx > 12)] = rgb("5a3224")
            gd[hole, :3] = inside[hole]
            g[door] = gd
        paste(play, grade_arr, x, FLOOR - im.size[1] + 1)
        items.append(item(nm, "gen:" + nm, "building", [x, FLOOR - im.size[1] + 1, im.size[0], im.size[1] - 1], cls="structure"))
    pr = load_gen("street_props")
    pa = as_array(pr)
    pa[..., :3] *= np.array([0.66, 0.6, 0.78], dtype=np.float32)
    px = 470
    paste(play, pa, px, FLOOR - pr.size[1])
    items.append(item("props_1", "gen:street_props", "props", [px, FLOOR - pr.size[1], pr.size[0], pr.size[1]]))
    no_gold(play)
    pe = canvas(RW, H)
    f = play[..., :3]
    lit = (f[..., 0] > 120) & (f[..., 0] > f[..., 2] + 50) & (f[..., 1] > 50) & (play[..., 3] > 0) & (np.arange(H)[:, None] < FLOOR - 30)
    pe[lit] = play[lit]
    ember(pe)
    # the light the lit windows and the open door throw on the street (the lead: no light fell on it): on the cobbles' top surface in front
    # of each, a banded strip (2 steps, edges following the stones' own rims), and the sill under each window warmed; no oval, no halo
    from scipy.ndimage import label as _label, find_objects as _fo
    lab, _n = _label(lit | (np.zeros_like(lit)))
    # only real windows: lit clusters on the two house fronts (the cart's orange planks once threw a detached strip: the strip critic)
    houses = [(-12, 148), (588, 760)]
    sources = [(sl[1].start, sl[1].stop) for sl in _fo(lab) if (sl[0].stop - sl[0].start) * (sl[1].stop - sl[1].start) >= 12
               and any(hx0 <= sl[1].start and sl[1].stop <= hx1 for hx0, hx1 in houses)]
    sources.append((-12 + 115, -12 + 140))  # the open doorway of the home
    warm = rgb("c06a3e")
    for (x0, x1) in sources:
        for band, (pad, k) in enumerate(((14, 0.22), (6, 0.42))):
            for y in range(FLOOR, FLOOR + 7 - band * 2):
                jag = rng(400 + x0 * 7 + y * 13 + band)  # ragged ends, a different cut on every row: light, not a painted bar
                xa = max(0, x0 - pad + int(jag.integers(-4, 5)) + (y - FLOOR))
                xb = min(RW, x1 + pad + int(jag.integers(-4, 5)) - (y - FLOOR))
                if xb <= xa:
                    continue
                fall = 1.0 - (y - FLOOR) / 8.0
                play[y, xa:xb, :3] = play[y, xa:xb, :3] * (1 - k * fall) + warm * (k * fall)
    no_gold(play)
    sp = OUT / "street"
    save(far, sp / "far.png")
    save(fe, sp / "far_emit.png")
    save(mid, sp / "mid.png")
    save(me, sp / "mid_emit.png")
    save(play, sp / "play.png")
    save(pe, sp / "play_emit.png")
    items.append(item("mid_houses", "gen:street_house_a+b (dark)", "building", [0, 96, MW, FLOOR - 96], layer="mid", cls="structure"))
    m = manifest("street", RW, items, True, {"far": FW, "mid": MW})
    (sp / "props.json").write_text(json.dumps(m, indent=1))
    print("street ok")


# ----------------------------------------------------------------------------------------------------------------------------- cliff
def rock(w: int, h: int, seed: int, base: str, crack: str, lit: str, size: float = 15.0) -> np.ndarray:
    """A rock mass at native size: irregular slabs (Voronoi), dark cracks, a lit rim on each slab's top-left (the moon's side)."""
    sid, mortar, rim = stones(w, h, size, seed, 1.9)  # tall slabs: strata of a cliff, not paving
    tone = rng(seed + 1).random(sid.max() + 1).astype(np.float32)
    nz = value_noise(w, h, 3, seed + 2)
    r = rgb(base)[None, None, :] + ((tone[sid] - 0.5) * 9 + (nz - 0.5) * 5)[..., None]
    keep = rng(seed + 3).random(sid.max() + 1) < 0.55  # not every slab is split from its neighbour: a face, not paving
    r[mortar & keep[sid]] = rgb(crack)
    r[rim & keep[sid]] = rgb(lit) + (tone[sid][rim & keep[sid]] - 0.5)[:, None] * 8
    out = np.zeros((h, w, 4), dtype=np.float32)
    out[..., :3] = r
    out[..., 3] = 255
    return out


def cliff(edge_x: int = 412) -> None:
    W, H = 640, 600
    far = canvas(W, H)
    cs = key_corner(Image.open(GEN / "cliff_cairnspire.png"), 14)
    ca = as_array(cs)
    ca[..., :3] *= np.array([0.8, 0.8, 0.95], dtype=np.float32)
    # the academy's own crag in the picture is a flat dark mass with a straight bottom (a box): kept only down to the castle's foot, then
    # the crag is drawn as rock following the picture's silhouette at that row, and on down to the plate's foot with jagged sides
    foot = 190  # picture rows below this are the flat crag
    CX = 404  # the academy across the gap (it runs off the right edge: it is bigger than the frame)
    ca[:188, :48, 3] = 0  # take 2 note kept: the lamp post on the crag's lip lit nothing (painted out)
    paste(far, ca[:foot], CX, 96)
    r = rng(51)
    row_on = np.nonzero(ca[foot - 1, :, 3] > 0)[0]
    lft, rgt = CX + int(row_on.min()), min(W - 1, CX + int(row_on.max()))
    rk = rock(W, H, 61, "1a1830", "13112a", "242140", 30.0)
    lft0 = lft
    topn = value_noise(W, 1, 4, 313)[0]
    for y in range(96 + foot - 9, 96 + foot):  # take 2 note kept: the rock rises over the castle's foot with a ragged top (no seam)
        for x in range(lft, rgt + 1):
            if y >= 96 + foot - 9 + int(topn[x] * 7):
                far[y, x] = rk[y, x]
    for y in range(96 + foot, H):
        lft = int(np.clip(lft + int(r.integers(-1, 3)) - (2 if y < 96 + foot + 6 else 0), 0, rgt - 40))
        rgt = W - 1
        k = float(np.clip((y - 96 - foot) / 220.0, 0, 1))  # down into the mist of the gap: the crag sinks into the sky's dark
        far[y, lft:rgt + 1] = rk[y, lft:rgt + 1]
        far[y, lft:rgt + 1, :3] = far[y, lft:rgt + 1, :3] * (1 - k) + rgb("100d18") * k
        far[y, lft, :3] = rgb("3a3456") * (1 - k) + rgb("100d18") * k
    no_gold(far)
    fe = canvas(W, H)
    f = far[..., :3]
    lt = (f[..., 0] > 120) & (f[..., 0] > f[..., 2] + 20) & (far[..., 3] > 0)
    fe[lt] = far[lt]
    ember(fe)
    # his cliff: the ledge's grass and top rock (from the generated ledge) along the top, rock below, the drop at the Edge (jagged face)
    play = canvas(W, H)
    ce = key_corner(Image.open(GEN / "cliff_edge.png"), 14)
    a = as_array(ce)
    night_grass(a)
    a[..., :3] *= np.array([0.7, 0.68, 0.82], dtype=np.float32)
    am = a[..., 3] > 0
    grass_top = int(np.nonzero(am.any(axis=1))[0][0])
    band = a[grass_top:grass_top + 22]
    bon = np.nonzero(band[12, :, 3] > 0)[0]
    right = int(bon.max())
    oy = FLOOR - 4
    pr = rock(W, H, 71, "1c1a2c", "121022", "282538", 28.0)
    x_end = edge_x
    for y in range(oy + 14, H):
        if y > oy + 20:
            # the face under the Edge: a jagged walk that leans back under the lip and out again (never pinned to a bound: a pinned walk
            # drew a straight vertical line, the lead's w_j3 note)
            lean = -1 if (y // 37) % 3 == 0 else (1 if (y // 37) % 3 == 2 else 0)
            x_end = int(np.clip(x_end + int(r.integers(-2, 3)) + lean, edge_x - 90, edge_x + 2))
            if x_end <= edge_x - 88:
                x_end += 3
        play[y, :x_end] = pr[y, :x_end]
        play[y, x_end - 1, :3] = rgb("4a4466")  # the face's lit lip
    seg = band[:, 30:right + 1]
    sw = seg.shape[1]
    x = edge_x - sw
    while x > -sw:
        paste(play, seg, x, oy)
        x -= sw - 6
    # both rocks end in jagged undersides above y 600 (sky islands, the opening's world): the camera's ease down to CamDrop (320, 780) for the
    # fall's join passes them into open sky, never a cut-off bottom edge
    from w_cliff import underside
    ub = underside(lft0 - 8, W, 480, 592, 341)
    for x in range(max(0, lft0 - 8), W):
        far[ub[x - (lft0 - 8)]:, x, 3] = 0
    pb = underside(-40, edge_x + 10, 500, 594, 342)
    for x in range(0, min(W, edge_x + 10)):
        play[pb[x + 40]:, x, 3] = 0
    items = [item("ledge_1", "gen:cliff_edge", "structure", [0, FLOOR - 4, edge_x, H - FLOOR + 4], cls="structure"),
             item("cairnspire", "gen:cliff_cairnspire + code:crag", "building", [CX, 96, W - CX, H - 96], layer="far", cls="structure")]
    no_gold(play)
    sp = OUT / "cliff"
    save(far, sp / "far.png")
    save(fe, sp / "far_emit.png")
    save(play, sp / "play.png")
    m = manifest("cliff", 640, items, True, {"far": 640}, made="tools/r27/w_spaces.py cliff (Run 27 lane W, take 1 + notes: no lamp post, ragged castle foot, undersides)")
    m["edge_x"] = edge_x
    (sp / "props.json").write_text(json.dumps(m, indent=1))
    print("cliff ok", right)


def main() -> None:
    which = [a for a in sys.argv[1:] if not a.startswith("--")]
    w = which[0] if which else "all"
    if w in ("home", "all"):
        home()
    if w == "home_b":
        home_b()
    if w in ("street", "all"):
        street()
    if w in ("cliff", "all"):
        cliff()


if __name__ == "__main__":
    main()
