"""Run 28 lane W: the Greatwood's arena for lane B's boss room (rooms/boss/forest_boss.tscn): one screen, 640x360, screen-fixed, the floor
line at y 320, root shelves with their tops at y 264 (x 152-232 and 408-488), the Greatwood's bole filling x ~520-640 and running off the top
with its hollow behind the heart's rest point (x ~470, y ~150). The box round the heart (x 400-560, y 90-220) stays calm and dark: the two
darkest hollow steps, no vein brighter than #6b4230, no shaft crossing it (greatwood.md; B's ask).

  python tools/r28/w_arena.py [--preview]

Writes art/arenas/forest/arena_{back,mid,play,emit,fg}.png (+ arena.json: the floor line, the shelves, the calm box).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r27"))
from w_kit import (ROOT, canvas, fill, no_gold, paste, rgb, rng, save)  # noqa: E402
from w_forest import (gen, to_ramp, veins, ichor_tone, wash, tall_trunk, moss_strands, ground, warm_wash, mist_band)  # noqa: E402
import w_forest as F  # noqa: E402

OUT = ROOT / "art" / "arenas" / "forest"
W, H = 640, 360
FLOOR = 320
SHELF_Y = 264
SHELVES = [(152, 232), (408, 488)]
CALM = (400, 90, 560, 220)
BOLE_X = 520


def back() -> np.ndarray:
    c = canvas(W, H)
    c[..., :3] = rgb("0c1823")
    c[..., 3] = 255
    r0 = rng(605)
    for y0, col in ((170, "12242f"), (250, "193340")):  # two haze steps, their edges wandering (no ruled band)
        for x in range(W):
            fill(c, x, y0 + int(4 * np.sin(x / 37.0) + r0.normal(0, 0.6)), x + 1, H, rgb(col))
    r = rng(601)
    trunks = [gen(f"forest_trunk_{i}") for i in range(4)]
    x = -20
    k = 0
    while x < BOLE_X:
        t = trunks[k % 4]
        tt = tall_trunk(t[:, ::-1] if k % 2 else t, FLOOR + 6, 70 + k)
        v = veins(tt)
        to_ramp(tt, ["070e15", "0c1823", "12242f", "193340"])
        tt[v, :3] = rgb("12242f")
        paste(c, tt, x, FLOOR + 6 - tt.shape[0])
        x += int(r.integers(110, 170))
        k += 1
    # the closed canopy (no shafts here: the only light is the veins and one gap behind the boss, greatwood.md)
    for x in range(W):
        base = 40 + int(10 * np.sin(x / 31.0) + 5 * np.sin(x / 9.0))
        fill(c, x, 0, x + 1, base, rgb("070e15"))
        if (x // 3) % 4 == 0:
            fill(c, x, base - 3, x + 1, base, rgb("12242f"))
    moss_strands(c, 611, 22)
    # the one gap in the closed canopy, behind the heart: a ragged hole of pale sky-teal (the only cool light here besides the veins)
    for x in range(430, 520):
        d = int(10 + 8 * np.sin((x - 430) / 90.0 * np.pi) + 2 * np.sin(x / 3.0))
        fill(c, x, 0, x + 1, max(0, d - 8), rgb("2c545b"))
    big = canvas(W, 720)
    big[360:] = c
    mist_band(big, 205 - 0, "193340", "12242f", 606, 8)  # over the back trunks' bole joins
    c[:] = big[360:]
    # the mist band at the floor's foot behind the fight
    fill(c, 0, FLOOR - 26, W, FLOOR - 18, rgb("193340"))
    no_gold(c)
    return c


def bole() -> tuple[np.ndarray, np.ndarray]:
    """The Greatwood's own bole on the right, from our pro piece (or the mid copy's trunk), its veins toned to the world Ichor and kept dim
    inside the calm box; the bole drawn on up past the frame's top."""
    m = canvas(W, H)
    e = canvas(W, H)
    p = ROOT / "art" / "wip" / "r28w" / "gen" / "arena_bole.png"
    if p.exists():
        g = np.asarray(Image.open(p).convert("RGBA")).astype(np.float32).copy()
        g[..., 3] = np.where(g[..., 3] >= 128, 255, 0)
        ys, xs = np.nonzero(g[..., 3])
        g = g[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    else:
        g = gen("forest_gw_mid")
    v = veins(g)
    g[..., :3] *= 0.85
    wash(g, v, 5)
    # B's ask (the lead's critic): the bole's veins in a dimmer RED-amber, no bright core, so the gold parry pod stands apart
    lv = 0.2126 * g[..., 0] + 0.7152 * g[..., 1] + 0.0722 * g[..., 2]
    g[v, :3] = rgb("5e2a1a")
    g[v & (lv > np.quantile(lv[v], 0.6) if v.any() else v), :3] = rgb("7a3418")
    # the bole up past the frame's top: the piece's own upper bark (rows 0..110) laid above it, joined by an ordered dither (never a drawn
    # flat column here: at this size a flat bole read as a box)
    up = g[0:110].copy()
    tt = np.zeros((H + 10, g.shape[1], 4), dtype=np.float32)
    base_y = H + 10 - g.shape[0]
    tt[base_y:] = g
    y = base_y
    bay = np.array([[0, 2], [3, 1]])
    while y > 0:
        y0 = max(0, y - 100)
        seg = up[110 - (y - y0) - 10:110 - 10] if y - y0 <= 100 else up[:100]
        hh = seg.shape[0]
        for k in range(hh):
            row = y0 + k
            if row >= tt.shape[0]:
                break
            near_join = (y - row) <= 6
            for x in range(tt.shape[1]):
                if seg[k, x, 3] == 0:
                    continue
                if near_join and tt[row, x, 3] > 0 and bay[row % 2][x % 2] < 2:
                    continue
                tt[row, x] = seg[k, x]
        y = y0
    vv = veins(tt)
    x0 = W - tt.shape[1]  # the bole's right part, flush with the frame's right edge
    paste(m, tt, x0, H - tt.shape[0] + 2)
    ev = np.zeros_like(tt)
    ev[vv] = tt[vv]
    paste(e, ev, x0, H - tt.shape[0] + 2)
    # the calm box: the bark there in the two darkest steps, veins in it one step (#6b4230) and not emissive
    x_a, y_a, x_b, y_b = CALM
    box = m[y_a:y_b, x_a:x_b]
    ms = box[..., 3] > 0
    l = 0.2126 * box[..., 0] + 0.7152 * box[..., 1] + 0.0722 * box[..., 2]
    warm = (box[..., 0] > box[..., 2] + 30) & ms
    box[ms & ~warm & (l >= 30), :3] = rgb("0c1823")
    box[ms & ~warm & (l < 30), :3] = rgb("070e15")
    box[warm, :3] = rgb("6b4230")
    e[y_a:y_b, x_a:x_b] = 0
    no_gold(m)
    return m, e


def play() -> np.ndarray:
    c = canvas(W, H)
    r = rng(621)
    # the floor: the Forest's own wet loam with a broken top (moss, root knuckles, puddles), on a 720-tall canvas then cut to the frame
    big = canvas(W, 720)
    ground(big, 0, W, r)
    c[FLOOR:H] = big[F.FR:F.FR + H - FLOOR]
    c[FLOOR - 6:FLOOR] = np.where(big[F.FR - 6:F.FR, :, 3:4] > 0, big[F.FR - 6:F.FR], c[FLOOR - 6:FLOOR])
    warm_wash(big, BOLE_X + 70, 70, F.FR - 6, 0.5)  # the bole's veins light the ground at its foot (warm, never gold)
    c[FLOOR - 6:H] = np.where(big[F.FR - 6:F.FR - 6 + H - FLOOR + 6, :, 3:4] > 0, big[F.FR - 6:F.FR - 6 + H - FLOOR + 6], c[FLOOR - 6:H])
    # the shelves (take 2, the lead's eye: "flat bars"): a mass of root and earth with a lit top edge, a ragged underside, roots hanging
    # from it, and one great root curving down from its end into the loam (what holds it up)
    for si, (a, b) in enumerate(SHELVES):
        rr = rng(640 + si)
        for x in range(a - 4, b + 4):
            edge = x < a or x >= b
            thick = 14 + int(5 * np.sin((x - a) / 9.0)) + int(rr.integers(0, 3))
            if edge:
                thick = 6
            fill(c, x, SHELF_Y, x + 1, SHELF_Y + thick, rgb("0c1018"))
            fill(c, x, SHELF_Y + 2, x + 1, SHELF_Y + thick - 2, rgb("1a1c24") if (x * 5) % 13 > 3 else rgb("242830"))  # cool root, never rust
            fill(c, x, SHELF_Y, x + 1, SHELF_Y + 1, rgb("507a76") if not edge else rgb("21434d"))
            fill(c, x, SHELF_Y + 1, x + 1, SHELF_Y + 3, rgb("2c545b") if not edge else rgb("0c1018"))  # moss on the top
            if rr.random() < 0.18:  # a hanging root
                ln = int(rr.integers(5, 22))
                for k in range(ln):
                    xx = x + int(round(np.sin(k / 4.0 + x)))
                    fill(c, xx, SHELF_Y + thick + k, xx + 1, SHELF_Y + thick + k + 1, rgb("0c1018"))
        leg_x = b - 6 if si == 0 else a + 2  # the supporting root, toward the arena's middle
        for y in range(SHELF_Y + 10, FLOOR + 1):
            t = (y - SHELF_Y - 10) / float(FLOOR - SHELF_Y - 10)
            xx = leg_x + int((1 if si == 0 else -1) * 14 * t * t)
            w = 7 + int(5 * t)
            fill(c, xx, y, xx + w, y + 1, rgb("1a1c24"))
            fill(c, xx, y, xx + 1, y + 1, rgb("2c545b"))
    # the roots that closed the way in (left edge), rising into the back wall
    for y in range(120, FLOOR + 1):
        w = int(18 + (y - 120) * 0.12 + 3 * np.sin(y / 9.0))
        fill(c, 0, y, w, y + 1, rgb("12242f"))
        fill(c, w - 1, y, w, y + 1, rgb("21434d"))
    no_gold(c)
    return c


def fg() -> np.ndarray:
    c = canvas(W, H)
    ink = rgb("070e15")
    # B's ask (the critic: "the arena reads flat"): a dark root mass rising from the bottom-left corner, away from the heart: <= 150 px
    # wide, never more than 30 px over the walk line; gnarled arcs with a 1 px cool rim and a few hanging root hairs
    r = rng(661)
    for k in range(5):
        x0 = int(r.integers(-20, 40))
        span = int(r.integers(70, 150))
        peak = FLOOR - int(r.integers(6, 30))
        th = int(r.integers(5, 11))
        for i in range(span):
            t = i / float(span)
            y = int(H - (H - peak) * np.sin(np.pi * min(1.0, t * 1.1)) + 2 * np.sin(i / 5.0))
            x = x0 + i
            if 0 <= x < 150:
                fill(c, x, y, x + 1, min(H, y + th + int(4 * (1 - t))), ink)
                fill(c, x, y, x + 1, y + 1, rgb("12242f"))
                if r.random() < 0.05:
                    fill(c, x, y + th, x + 1, min(H, y + th + int(r.integers(3, 9))), ink)
    fill(c, 0, H - 14, 130, H, ink)
    for (x0, dirn) in ((0, 1), (W - 1, -1)):
        for i in range(150):
            th = max(0, int(46 - i * 0.3 + 6 * np.sin(i / 8.0)))
            x = x0 + dirn * i
            fill(c, x, 0, x + 1, th, ink)
    return c


def main() -> None:
    L = {"arena_back": back()}
    L["arena_mid"], L["arena_emit"] = bole()
    L["arena_play"] = play()
    L["arena_fg"] = fg()
    for n, a in L.items():
        save(a, OUT / f"{n}.png")
    (OUT / "arena.json").write_text(json.dumps({"made_by": "tools/r28/w_arena.py (Run 28 lane W)", "size": [W, H], "floor_y": FLOOR,
                                               "shelves": [[a, SHELF_Y, b - a] for a, b in SHELVES], "calm_box": list(CALM),
                                               "bole_x": BOLE_X, "emit_gain": 1.5,
                                               "order": ["arena_back", "arena_mid", "arena_emit (add, self_modulate 1.5)", "arena_play", "fighters",
                                                         "arena_fg"]}, indent=1))
    if "--preview" in sys.argv:
        img = np.zeros((H, W, 4), dtype=np.float32)
        img[..., 3] = 255
        for n in ("arena_back", "arena_mid", "arena_play"):
            paste(img, L[n], 0, 0)
        img[FLOOR - 47:FLOOR, 250:266, :3] = rgb("8f80f0")
        img[150 - 20:150 + 20, 450:490, :3] = rgb("e0314a")  # the heart's stand-in (crimson danger)
        paste(img, L["arena_fg"], 0, 0)
        out = ROOT / "proofs" / "r28" / "w" / "arena_preview.png"
        Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA").convert("RGB").save(out)
    print("arena ok")


if __name__ == "__main__":
    main()
