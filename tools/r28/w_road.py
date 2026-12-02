"""Run 28 lane W: the road out of town and the old bridge over the gorge, in the morning (art/arenas/road/), for lane O's road scene
(rooms/story/spaces/road.tscn: Edge where the road ends, BridgeL/BridgeR/BreakX, the "Bridge" body O switches off at the break), and the
gorge backdrop for the awakening's fall (art/arenas/gorge/: strips that scroll UP as he falls).

  python tools/r28/w_road.py [--preview]

Road layers (scroll = (plate_w - 640) / (room_w - 640)): sky 0.06 (dawn bands, clouds), far 0.25 (across the gorge to the academy's crag:
our pixflux generation, graded down to the morning haze), mid 0.50 (the gorge's far wall, our pro generation in our own rock style), play
(the road's dirt and verge to the edge, the bridge drawn here: planks, rope rails, rot), fg 1.40 (grass and a rope post at the bottom edge).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r27"))
from w_kit import (ROOT, canvas, fill, key_corner, no_gold, paste, rgb, rng, save, as_array)  # noqa: E402

GEN = ROOT / "art" / "wip" / "r28w" / "gen"
OUT = ROOT / "art" / "arenas" / "road"
OUT_G = ROOT / "art" / "arenas" / "gorge"
RW = 1280
H = 360
FLOOR = 320
EDGE = 520  # the road ends: the bridge starts (BridgeL)
BREAK_X = 900
SCROLL = {"sky": 0.06, "far": 0.25, "mid": 0.50, "play": 1.0, "fg": 1.40}


def plate_w(layer: str) -> int:
    return int(round(640 + (RW - 640) * SCROLL[layer]))


def lum(a: np.ndarray) -> np.ndarray:
    return 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]


def tone_to(a: np.ndarray, lo: str, hi: str, gamma: float = 1.0, keep: float = 0.25) -> None:
    """Map a piece's luminance onto a lo..hi ramp (the haze baked into the layer), keeping `keep` of its own hue."""
    m = a[..., 3] > 0
    l = np.clip(lum(a) / 255.0, 0, 1) ** gamma
    tgt = rgb(lo)[None, None, :] + (rgb(hi) - rgb(lo))[None, None, :] * l[..., None]
    a[m, :3] = tgt[m] * (1 - keep) + a[m, :3] * keep * (tgt[m].mean(axis=1, keepdims=True) / np.maximum(1, a[m, :3].mean(axis=1, keepdims=True)))


def sky() -> np.ndarray:
    W = plate_w("sky")
    c = canvas(W, H)
    bands = ["3a3f6e", "44497a", "4e5384", "5a5c8c", "666494", "736c98", "80739a", "8c7a9a", "977f98"]
    r = rng(301)
    edges = [int(i * 30) for i in range(len(bands))] + [H]
    for i, col in enumerate(bands):
        c[edges[i]:edges[i + 1], :, :3] = rgb(col)
        c[edges[i]:edges[i + 1], :, 3] = 255
    for i in range(1, len(bands)):
        yb = edges[i]
        wave = (np.sin(np.arange(W) / (41.0 + i * 3)) * 2.0 + r.normal(0, 0.4, W)).round().astype(int)
        for x in range(W):
            d = wave[x]
            if d > 0:
                c[yb:yb + d, x, :3] = rgb(bands[i - 1])
            elif d < 0:
                c[yb + d:yb, x, :3] = rgb(bands[i])
    mid = np.asarray(Image.open(ROOT / "art" / "arenas" / "opening" / "r21" / "mid.png").convert("RGBA")).astype(np.float32)
    for (px, py, pw, ph, side), (sx, sy) in zip([(0, 380, 89, 44, "L"), (0, 623, 130, 71, "L")], [(60, 30), (420, 14)]):
        cl = mid[py:py + ph, px:px + pw].copy()
        cl = np.concatenate([cl[:, ::-1], cl], axis=1) if side == "L" else np.concatenate([cl, cl[:, ::-1]], axis=1)
        l = (0.3 * cl[..., 0] + 0.59 * cl[..., 1] + 0.11 * cl[..., 2]) / 255.0
        cl[..., :3] = rgb("5a5c8c") + (rgb("8c7a9a") - rgb("5a5c8c")) * np.clip(l * 1.5, 0, 1)[..., None]
        paste(c, cl, sx, sy)
    no_gold(c)
    return c


def far() -> np.ndarray:
    W = plate_w("far")
    c = canvas(W, H)
    v = as_array(Image.open(GEN / "road_far.png").convert("RGBA"))
    # drop its own sky (the bright top): keep only what is darker than the clouds, the ridges and the crag
    l = lum(v)
    v[(l > 190) & (np.arange(v.shape[0])[:, None] < 120), 3] = 0
    from scipy.ndimage import label
    lab, n = label(v[..., 3] > 0)
    if n:
        sizes = np.bincount(lab.ravel())
        sizes[0] = 0
        big = np.argsort(sizes)[::-1][:3]
        v[~np.isin(lab, big), 3] = 0
    tone_to(v, "2a2c52", "8c86b0", gamma=1.1, keep=0.2)
    y = 300 - v.shape[0]
    for x, piece in ((200, v), (-200, v[:, ::-1]), (600, v[:, ::-1])):
        paste(c, piece, x, y)
    fill(c, 0, 300, W, H, rgb("2a2c52"))  # the far land under the vista (behind the road and the gorge's rim)
    no_gold(c)
    return c


def mid() -> np.ndarray:
    """The gorge seen through the gap under the bridge: its far wall from the far rim (y RIM, ragged) down past the frame's bottom, our pro
    rock in our own style, toned into the morning shade. Only where the gorge opens (right of the road's end); nothing above the rim."""
    W = plate_w("mid")
    c = canvas(W, H)
    RIM = 306
    p = GEN / "gorge_wall_pro.png"
    if p.exists():
        w = as_array(Image.open(p).convert("RGBA"))
        tone_to(w, "1c1d36", "5a5880", gamma=1.0, keep=0.3)
        x0 = 230  # plate px of the road's end at the camera's right stop (world 520 at scroll 0.5 with the camera's left near 600)
        x = x0
        k = 0
        while x < W:
            sx = (k * 97) % 128  # a different cut of the same wall each time, never mirrored (a mirror makes faces)
            piece = w[:, sx:sx + 128]
            paste(c, piece, x, RIM)
            x += 128
            k += 1
        r = rng(341)
        for xx in range(x0, W):  # the far rim: ragged earth and grass on the wall's top edge
            d = int(r.integers(0, 4))
            c[RIM - d:RIM + 1, xx, :3] = rgb("2a3048")
            c[RIM - d:RIM + 1, xx, 3] = 255
            if r.random() < 0.3:
                c[RIM - d - 2:RIM - d, xx, :3] = rgb("2c545b")
                c[RIM - d - 2:RIM - d, xx, 3] = 255
        c[RIM:, x0:x0 + 3, 3] = 0
        # depth: the wall darkens as it falls away (the gorge's shade), and a mist band lies across it low down
        for y in range(RIM + 1, H):
            k = min(1.0, (y - RIM) / 46.0)
            m = c[y, :, 3] > 0
            c[y, m, :3] = c[y, m, :3] * (1.0 - 0.72 * k) + rgb("0c0e1a") * (0.72 * k)
        for y in range(H - 22, H - 14):
            m = c[y, :, 3] > 0
            c[y, m, :3] = c[y, m, :3] * 0.6 + rgb("3a3f6e") * 0.4
    no_gold(c)
    return c


def bridge(c: np.ndarray) -> list[dict]:
    """The old bridge from EDGE to the frame's right: planks on two stringers, rope rails sagging between posts, rot visible (dark wet
    planks, a split one, a missing one, moss on the posts), so the break is foreshadowed before it happens."""
    r = rng(311)
    wood = [rgb("3b221f"), rgb("4e2e24"), rgb("6b4230")]
    rot = rgb("1c2a2c")
    x = EDGE
    k = 0
    while x < RW + 8:
        w = 6
        near = abs(x - BREAK_X) < 70  # the lead's note: the rot must read BEFORE the break: the 140 px round BreakX clearly sick
        missing = k in (41, 42) or (near and k % 4 == 1)
        if not missing:
            col = wood[int(r.integers(0, 3))].copy()
            rotten = r.random() < 0.18 or near
            if rotten:
                col = col * 0.55 + rot * 0.45
            sag = (1 if (k % 5 == 2 and r.random() < 0.4) else 0) + (2 if near and k % 3 == 0 else (1 if near else 0))
            for yy in range(4):
                fill(c, x, FLOOR + yy + sag, min(RW, x + w), FLOOR + yy + sag + 1, col * (1.0 if yy else 1.18))
            if rotten and (near or r.random() < 0.5):  # a split down the plank
                fill(c, x + 2, FLOOR + sag, x + 3, FLOOR + 4 + sag, rgb("120f18"))
            if near and r.random() < 0.35:  # damp amber rot seeping from the plank's underside (dim, below danger)
                fill(c, x + 1, FLOOR + 4 + sag, x + 4, FLOOR + 6 + sag, rgb("6b4230"))
        x += w + 1
        k += 1
    fill(c, EDGE, FLOOR + 4, RW, FLOOR + 6, rgb("2a1a18"))  # the stringer under the planks
    # posts every 96 px, rope rails sagging between them (a catenary drawn 1 px), drop ropes every 12 px
    posts = list(range(EDGE + 4, RW + 96, 96))
    for px in posts:
        sick = abs(px - BREAK_X) < 110
        fill(c, px, FLOOR - 30, px + 4, FLOOR + 8, rgb("3b221f"))
        fill(c, px, FLOOR - 30, px + 1, FLOOR + 8, rgb("6b4230"))
        fill(c, px + 1, FLOOR - 31, px + 4, FLOOR - 29, rgb("2c3a34"))  # moss on its cap
        if sick:  # moss creeping down it, a dark wet split, an amber rot stain
            fill(c, px, FLOOR - 29, px + 4, FLOOR - 20, rgb("2c3a34"))
            fill(c, px + 2, FLOOR - 18, px + 3, FLOOR + 6, rgb("120f18"))
            fill(c, px + 1, FLOOR - 8, px + 3, FLOOR - 3, rgb("6b4230"))
    for a, b in zip(posts[:-1], posts[1:]):
        for xx in range(a + 4, b):
            t = (xx - a - 4) / float(b - a - 4)
            sagk = 16 if a < BREAK_X < b else 7  # the rail over the break sags (a frayed rope)
            yy = int(FLOOR - 26 + sagk * (1 - (2 * t - 1) ** 2))
            fill(c, xx, yy, xx + 1, yy + 1, rgb("8a7a6a"))
            if (xx - a) % 12 == 0:
                fill(c, xx, yy + 1, xx + 1, FLOOR, rgb("6a5a50"))
    return [{"id": "bridge", "piece": "code:bridge", "class": "structure", "rule": "structure", "layer": "play",
             "rect": [EDGE, FLOOR - 31, RW - EDGE, 31 + 8]}]


def play() -> tuple[np.ndarray, list[dict]]:
    c = canvas(RW, H)
    items: list[dict] = []
    # the road: packed earth with ruts and a stony verge, to the edge
    r = rng(321)
    for y in range(FLOOR, H):
        for x in range(0, EDGE):
            n = r.random()
            col = rgb("3a3048") if n < 0.55 else (rgb("43384f") if n < 0.85 else rgb("2e2638"))
            c[y, x, :3] = col * (1.0 - 0.012 * (y - FLOOR))
            c[y, x, 3] = 255
    fill(c, 0, FLOOR, EDGE, FLOOR + 1, rgb("6a6080"))  # the morning on the road's top edge
    for x in range(0, EDGE, 37):  # ruts
        fill(c, x, FLOOR + 6, x + 22, FLOOR + 7, rgb("261f30"))
    # take 2: the verge from our generated ground pieces (moss, roots, stones in the soil), toned to the painting's morning greys and
    # greens, laid along the road's top so its edge is broken, not a flat purple block
    segs = []
    for i in (0, 2, 3):
        p_ = GEN / f"forest_floor_{i}.png"
        if p_.exists():
            g = np.asarray(Image.open(p_).convert("RGBA")).astype(np.float32).copy()
            g[..., 3] = np.where(g[..., 3] >= 128, 255, 0)
            surf = int(np.argmax((g[..., 3] > 0).mean(axis=1) > 0.6))
            lg = (0.2126 * g[..., 0] + 0.7152 * g[..., 1] + 0.0722 * g[..., 2]) / 255.0
            lo, hi = rgb("2a2836"), rgb("6e7062")
            g[..., :3] = lo + (hi - lo) * np.clip(lg * 1.8, 0, 1)[..., None]
            mossy = (np.asarray(Image.open(p_).convert("RGB")).astype(int)[..., 1] > np.asarray(Image.open(p_).convert("RGB")).astype(int)[..., 0] + 12)
            g[mossy & (g[..., 3] > 0), :3] = g[mossy & (g[..., 3] > 0), :3] * np.array([0.8, 1.05, 0.75], dtype=np.float32)
            segs.append((g, surf))
    x = -10
    k = 0
    while segs and x < EDGE - 40:
        g, surf = segs[k % len(segs)]
        if k % 2:
            g = g[:, ::-1]
        g = g[:, :max(1, min(g.shape[1], EDGE - 6 - x))]
        paste(c, g, x, FLOOR - surf)
        x += g.shape[1] - 8
        k += 1
    # the edge: the earth breaks off in a ragged cliff lip falling into the gorge
    for y in range(FLOOR, H):
        lip = EDGE + int(6 * np.sin(y / 5.0)) - (y - FLOOR) // 2
        fill(c, max(0, lip), y, EDGE + 8, y + 1, rgb("2e2638"))
    # grass tufts on the verge (night-dew teal, never lime)
    for x in range(4, EDGE - 4, 5):
        h = int(r.integers(1, 5))
        fill(c, x, FLOOR - h, x + 1, FLOOR, rgb("2c545b") if r.random() < 0.6 else rgb("3b666a"))
    # what people left by the road: a signpost (no letters), a barrow, a woodpile, stones, a dead tree leaning over the edge
    plan = [("town_props_1", 120, "signpost", "human_trace"), ("town_props_7", 230, "barrow", "work"), ("town_props_15", 330, "woodpile", "cluster"),
            ("town_tree_2", 410, "dead_tree", "unsettling")]
    for name, x, pid, tag in plan:
        im = np.asarray(Image.open(GEN / f"{name}.png").convert("RGBA")).astype(np.float32).copy()
        im[..., 3] = np.where(im[..., 3] >= 128, 255, 0)
        ys, xs = np.nonzero(im[..., 3])
        im = im[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        im[..., :3] = im[..., :3] * np.array([0.62, 0.64, 0.82], dtype=np.float32) + np.array([4, 6, 16], dtype=np.float32)
        if pid == "signpost":
            f = im[..., :3]
            l = 0.2126 * f[..., 0] + 0.7152 * f[..., 1] + 0.0722 * f[..., 2]
            pale = l > 110
            from scipy.ndimage import binary_fill_holes
            sheet = binary_fill_holes(pale)
            if pale.any():
                im[sheet & ~pale & (im[..., 3] > 0), :3] = f[pale].mean(axis=0)
        h_, w_ = im.shape[:2]
        paste(c, im, x, FLOOR - h_)
        for xx in range(x - 1, x + w_ + 1):  # the contact shadow
            if 0 <= xx < RW:
                c[FLOOR:FLOOR + 2, xx, :3] *= 0.5
        items.append({"id": pid, "piece": "gen:" + name, "class": "prop", "rule": "props", "layer": "play", "rect": [x, FLOOR - h_, w_, h_], "tag": tag})
    deck = canvas(RW, H)  # O's ask: the bridge on its own picture (DeckArt), so it can break at BreakX with the gorge showing below
    items += bridge(deck)
    no_gold(deck)
    save(deck, OUT / "deck.png")
    no_gold(c)
    return c, items


def fg() -> np.ndarray:
    W = plate_w("fg")
    c = canvas(W, H)
    ink = rgb("0c0a14")
    r = rng(331)
    x = 20
    while x < W:
        for t in range(int(r.integers(14, 30))):
            tx = x + int(r.integers(0, 70))
            th = int(r.integers(5, 20))
            if 0 <= tx < W:
                c[H - th:H, tx, :3] = ink
                c[H - th:H, tx, 3] = 255
        x += int(r.integers(260, 420))
    return c


def gorge() -> None:
    """The awakening's backdrop: the gorge walls passing UP as he falls, the dying Forest far below. Strips 640 wide (screen-fixed in x),
    tall, read by lane O's awakening (it scrolls them up at its own rate)."""
    p = GEN / "gorge_wall_pro.png"
    q = GEN / "gorge_floor_pro.png"
    if not p.exists():
        return
    w = as_array(Image.open(p).convert("RGBA"))
    tone_to(w, "141428", "5e5c84", gamma=1.05, keep=0.3)
    HG = 1024
    BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0

    def column(width: int, shift: int, seed: int) -> np.ndarray:
        """The wall texture tiled down HG px: each tile cut at its own x offset (never mirrored: a mirror draws faces), joined to the one
        above over 40 px by an ordered-dither mask (alpha stays 0/255)."""
        col = canvas(width, HG)
        tw = w.shape[1]
        y = 0
        k = 0
        while y < HG:
            off = (shift + k * 83) % tw
            tile = np.concatenate([w[:, off:], w[:, :off]], axis=1)
            reps = int(np.ceil(width / tw)) + 1
            tile = np.concatenate([tile] * reps, axis=1)[:, :width]
            th = tile.shape[0] - 40  # the generated wall has mist in its bottom rows: overlap past it
            if k > 0:
                yy, xx = np.mgrid[0:40, 0:width]
                keep_new = (yy / 40.0) > BAYER[yy % 4, xx % 4]
                band = col[y:y + 40].copy()
                band[keep_new] = tile[:40][keep_new]
                col[y:y + 40] = band
                paste(col, tile[40:th], 0, y + 40)
            else:
                paste(col, tile[:th], 0, y)
            y += th - 40 if k > 0 else th - 40
            k += 1
        return col

    far_c = column(640, 30, 1)
    far_c[..., :3] = far_c[..., :3] * 0.42 + rgb("0c0e1a") * 0.58
    save(far_c, OUT_G / "far.png")
    near = canvas(640, HG)
    lw = column(220, 0, 2)
    rw = column(220, 140, 3)
    r = rng(351)
    yy = np.arange(HG)
    edge_l = (150 + 26 * np.sin(yy / 61.0) + 12 * np.sin(yy / 17.0) + r.normal(0, 1.0, HG)).astype(int)
    edge_r = (470 - 26 * np.sin(yy / 53.0 + 1.3) - 12 * np.sin(yy / 19.0) + r.normal(0, 1.0, HG)).astype(int)
    for y in range(HG):
        el = max(0, min(219, edge_l[y]))
        near[y, :el] = lw[y, :el]  # the texture stays put: only the edge moves
        er = max(420, min(639, edge_r[y]))
        near[y, er:] = rw[y, er - 420:220]
        near[y, max(0, el - 2):el, :3] = near[y, max(0, el - 2):el, :3] * 0.6 + rgb("8c86b0") * 0.4  # the lit lip of each wall
        near[y, er:er + 2, :3] = near[y, er:er + 2, :3] * 0.6 + rgb("8c86b0") * 0.4
    save(near, OUT_G / "mid.png")
    if q.exists():
        f = as_array(Image.open(q).convert("RGBA"))
        tone_to(f, "070e15", "507a76", gamma=1.0, keep=0.45)
        bottom = canvas(640, 256)
        for x, piece in ((-64, f), (192, f[:, ::-1]), (448, f)):
            paste(bottom, piece, x, 0)
        no_gold(bottom)
        save(bottom, OUT_G / "bottom.png")
    (OUT_G / "README.json").write_text(json.dumps({"made_by": "tools/r28/w_road.py (Run 28 lane W)", "far": "the air and the far wall, 640x1024",
                                                    "mid": "the two near walls, 640x1024, transparent between", "bottom": "the dying Forest far below, 640x256",
                                                    "scroll": "far 0.5, mid 1.0 of the fall's speed; tile vertically (the strips repeat at 1024)"}, indent=1))


def preview(L: dict[str, np.ndarray], out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    for name, cam in (("left", 0), ("middle", 213), ("right", 427), ("door", 640)):
        img = np.zeros((H, 640, 4), dtype=np.float32)
        img[..., 3] = 255
        for ln in [k for k in ("sky", "far", "mid", "play") if k in L]:
            a = L[ln]
            k = 1.0 - (a.shape[1] - 640.0) / (RW - 640.0)
            paste(img, a, round(cam * k) - cam, 0)
        img[FLOOR - 47:FLOOR, 300:316, :3] = rgb("8f80f0")
        a = L["fg"]
        k = 1.0 - (a.shape[1] - 640.0) / (RW - 640.0)
        paste(img, a, round(cam * k) - cam, 0)
        Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA").convert("RGB").save(out / f"road_{name}.png")


def painted_far() -> np.ndarray | None:
    """Take 2 (the joins critic: "the road looks flat: banded sky, a plain mesa block"): ONE painted backdrop with its light in it (pro,
    style: O's kept forest shot): the morning sky, a ragged far ridge, the gorge falling into mist with the dying forest and its dim
    red-amber far below. 640 wide, extended to 1000 by its own right part mirrored (the join dithered) so it scrolls at 0.56 and the
    painting's near-left outcrop leaves the frame as the camera walks to the bridge. Graded down (the hero stays the brightest)."""
    p = GEN / "road_paint_raw.png"
    if not p.exists():
        return None
    a = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32)[12:372, 24:664].copy()
    a[..., 3] = 255
    for y in range(326, H):  # the lead's note: the deck hung over a dark band: the gorge's mist carries on under it
        k = min(0.55, (y - 326) / 30.0)
        c_row = a[y, 300:, :3]
        a[y, 300:, :3] = c_row * (1 - k) + np.array([92, 104, 140], dtype=np.float32) * k
    c = a  # static (scroll 0): a mirrored extension drew a symmetric crag (a face); the near-left outcrop is the cliff the road
    # came along, seen behind the bridge's start from the right stop
    c[..., :3] = c[..., :3] * 0.72 + np.array([6, 8, 16], dtype=np.float32)
    # W7: the morning sky must stay under the hero (frame p98 <= 125): luma above 105 compressed (x0.45 of the excess), hue kept
    lum = 0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]
    hot = lum > 98
    k = np.where(hot, (98 + (lum - 98) * 0.4) / np.maximum(lum, 1), 1.0)
    c[..., :3] = c[..., :3] * k[..., None]
    no_gold(c)
    return c


def main() -> None:
    pf = painted_far()
    if pf is not None:
        SCROLL["far"] = (pf.shape[1] - 640) / float(RW - 640)
        L: dict[str, np.ndarray] = {"far": pf}
    else:
        L = {"sky": sky(), "far": far(), "mid": mid()}
    L["play"], items = play()
    L["fg"] = fg()
    for n, a in L.items():
        save(a, OUT / f"{n}.png")
    for old in ("sky", "mid"):  # take 2: the painted far band replaces the code sky and gorge wall
        for f_ in (OUT / f"{old}.png", OUT / f"{old}.png.import"):  # the .import too: Godot still loads a stale picture through it
            if old not in L and f_.exists():
                f_.unlink()
    m = {"room": "road", "made_by": "tools/r28/w_road.py (Run 28 lane W)", "room_w": RW, "floor_y": FLOOR,
         "plates": {n: L[n].shape[1] for n in ("sky", "far", "mid", "fg") if n in L}, "scroll": SCROLL, "sky": True,
         "parallax": "plate pixel p is on screen at world x = p + L * (1 - (plate_w - 640) / (room_w - 640)), L = the camera's left edge",
         "items": items}
    (OUT / "props.json").write_text(json.dumps(m, indent=1))
    gorge()
    if "--preview" in sys.argv:
        preview(L, ROOT / "proofs" / "r28" / "w" / "road_preview")
    print("road ok")


if __name__ == "__main__":
    main()
