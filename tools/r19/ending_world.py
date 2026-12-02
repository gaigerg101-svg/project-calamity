#!/usr/bin/env python3
"""Run 19 lane C: the world of the ending (the lead: lane B's ride and endings sat on flat bands and pale rods). No mock-up is read.

  art/arenas/bottom/ride/sky_night.png, sky_dawn.png          640 x 300  the ride's sky (the Fall's own shared sky: the storm torn open
                                                                         with the moon, then the dawn), its horizon on the last row; lane B
                                                                         dissolves night -> dawn as `dawn` climbs, its cloud sea in front
  art/arenas/bottom/shore/sky_dawn.png, sky_storm.png,           640 x 300  the Bottom's sky over the lake: the dawn (the choice), the storm
          sky_storm_lit.png, sky_sun.png                                     (the kill: heavier), the storm lit by lightning (the dead god shows
                                                                         on the horizon), the first sun (the spare); horizon on the last row
  art/arenas/fall/ground/bottom.png                             1184 x 662  the Bottom itself, redrawn at the same size and anchors (ground row
                                                                         561, his landing column 740): far hazed ranges, the dead god's skull
                                                                         and ribs (PixelLab pieces, hazed) on the far shore, the near ribs as
                                                                         shaded bone (not rods), the amber Ichor lake with glints and mist, a
                                                                         stony, Ichor-stained shore with thrown masonry (PixelLab rubble)
    python tools/r19/ending_world.py
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r18"))
import kit  # noqa: E402
from kit import Canvas, c  # noqa: E402

ROOT = kit.ROOT
SHARED = ROOT / "art/arenas/shared"
OUT = ROOT / "art/arenas/bottom"
for k, v in {"yard_06": "#774a78", "yard_07": "#94587a", "yard_08": "#b0687a", "yard_09": "#c97f6e", "yard_10": "#dc9a64",
             "dream_06": "#8173a6", "dream_07": "#9a8cb8", "dream_08": "#b3a2c4", "dream_09": "#cdb2c0"}.items():
    kit.P.setdefault(k, v)


_FLAT_SKY: dict = {}


def _crop(state: int, x0: int, w: int = 704, gain: float = 1.0, warm: float = 0.0) -> Image.Image:
    """The shared sky at `state`, drawn FLAT (tools/r18/sky.py make_flat: hard bands, no ordered dither; lane B: dither reads as 2 px dot
    blocks in the ride's and endings' whole-frame 2x), cropped."""
    if state not in _FLAT_SKY:
        sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r18"))
        import sky as skymod  # noqa: E402
        _FLAT_SKY[state] = skymod.make_flat(state).im.convert("RGBA")
    im = _FLAT_SKY[state].crop((x0, 0, x0 + w, 300))
    if gain != 1.0 or warm:
        im = kit.snap(im, gain=gain, warm=warm)
    return im


def _save(im, rel: str, used: list[str]) -> Path:
    p = ROOT / "art/arenas" / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    (im.im if isinstance(im, Canvas) else im).save(p)
    kit.record(p, "tools/r19/ending_world.py", used)
    return p


# ------------------------------------------------------------------ the Bottom
LAKE = False  ## Run 19: the lake read as "an orange slab with white dots" (B2 critic); the far ridges come down to the shore
GOD_ON = False  ## Run 19: the dead god removed (the B2 critic, 2 twice); True rebuilds the old far shore and ribs
W, H, G = 1184, 760, 561  ## 98 rows more than bottom.png's frame: the shore's dark goes on under the lowest camera
SHORE_X = 790


def _haze_piece(cv: Canvas, name: str, x0: int, y0: int, k: float, crop: tuple | None = None, flip: bool = False) -> None:
    """A PixelLab piece hazed into what is behind it (dead_god.py's way): the smoothed backdrop moved toward the piece's own light by k."""
    src = kit.load_piece(name)
    if crop:
        src = src.crop(crop)
    if flip:
        src = src.transpose(Image.FLIP_LEFT_RIGHT)
    arr = np.asarray(cv.im).astype(np.float32)
    import cv2
    smooth = cv2.blur(arr[..., :3], (13, 13))
    lums = [kit._lum(p) for p in src.getdata() if p[3]]
    lo, hi = min(lums), max(lums)
    out = Image.new("RGBA", src.size, (0, 0, 0, 0))
    sp, op = src.load(), out.load()
    for y in range(src.height):
        for x in range(src.width):
            p = sp[x, y]
            bx, by = x0 + x, y0 + y
            if not p[3] or not (0 <= bx < W and 0 <= by < H):
                continue
            bg = smooth[by, bx] / 255.0
            t = (kit._lum(p) - lo) / max(1e-6, hi - lo)
            # Run 19 C (the B1 critic): a silhouette with mass, not outline strokes: the backdrop a step darker and cooler, a whisper of
            # the piece's own light inside (k scales how far the god stands out)
            f = 1.0 - k * (0.32 - 0.14 * min(1.0, t * 1.3))
            col = [min(1.0, bg[0] * f * 0.95), min(1.0, bg[1] * f * 0.97), min(1.0, bg[2] * f * 1.05)]
            op[x, y] = (int(col[0] * 255), int(col[1] * 255), int(col[2] * 255), 255)
    cv.paste(kit.snap(out), x0, y0)


def _rib(cv: Canvas, base_x: int, lean: int, height: int, thick: int, ramp: list[str], broken: bool, seed: int) -> None:
    """One great rib out of the ground, curving up and over toward the lake: a tapering bone with cylinder shading across its width (lit edge
    toward the dawn, a mid, a shadow side), pores, a crack or two, a broken tip when `broken`; it rises from under the shore."""
    rng = random.Random(seed)
    steps = height * 2
    pts = []
    for i in range(steps + 1):
        u = i / steps
        x = base_x + lean * (u ** 1.6)
        y = G + 6 - height * math.sin(u * math.pi * 0.5)
        pts.append((x, y, u))
    end = 0.86 if broken else 1.0
    for x, y, u in pts:
        if u > end:
            break
        w = thick * (1.0 - 0.55 * u)
        for d in range(-int(w), int(w) + 1):
            s = (d + w) / (2 * w + 1e-6)  # 0 the dawn side .. 1 the far side
            v = 0.95 - 0.8 * s
            if rng.random() < 0.035:
                v -= 0.25  # a pore
            px, py = int(round(x + d * 0.85)), int(round(y + d * 0.35))
            if 0 <= px < W and 0 <= py < H:
                cv.put(px, py, kit.ramp_at(ramp, max(0.0, min(1.0, v)), px, py))
    # cracks across it
    for _ in range(2):
        u = rng.uniform(0.2, 0.7)
        x, y, _u = pts[int(u * steps)]
        w = thick * (1.0 - 0.55 * u)
        for d in range(-int(w), int(w) + 1):
            if rng.random() < 0.8:
                px, py = int(round(x + d * 0.85)), int(round(y + d * 0.35 + 1))
                if 0 <= px < W and 0 <= py < H:
                    cv.put(px, py, c(ramp[0]))


VARIANT = {"dawn": dict(gain=1.0, warm=0.0), "storm": dict(gain=0.62, warm=-0.12), "sun": dict(gain=1.1, warm=0.1)}


def _grade(cv: Canvas, variant: str) -> Canvas:
    g = VARIANT[variant]
    if g["gain"] == 1.0 and not g["warm"]:
        return cv
    out = Canvas(cv.w, cv.h)
    out.im = kit.snap(cv.im, gain=g["gain"], warm=g["warm"])
    out.px = out.im.load()
    return out


def far_layer() -> Canvas:
    """The far ranges and the dead god on the far shore, hazed against the dawn sky (composited behind it for the haze, then cut away)."""
    cv = Canvas(W, H)
    sky = Image.open(SHARED / "s3/far.png").convert("RGBA").crop((360, 0, 360 + 704, 300))
    # the sky behind, placed where it shows at the reference camera (screen y 232 = the lake's far shore = stage y 532)
    for x in range(W):
        for y in range(0, G):
            sx, sy = min(703, x // 2), max(0, min(299, 300 - (G - 30 - y)))
            cv.put(x, y, sky.getpixel((sx, sy)))
    rng = random.Random(1919)
    for rank, (base, amp, ramp, top_c) in enumerate(((G - 62, 14, ["yard_03", "dream_03", "yard_02"], "yard_06"),
                                                      (G - 38, 9, ["yard_02", "gate_02", "yard_01"], "yard_05"))):
        ph = [rng.random() * 6.28 for _ in range(3)]
        for x in range(W):
            top = int(base + amp * math.sin(x / (120.0 - rank * 30) + ph[0]) + amp * 0.45 * math.sin(x / 37.0 + ph[1])
                      + 3 * math.sin(x / 9.0 + ph[2]))
            for y in range(top, G + 12):
                cv.put(x, y, c(top_c) if y == top else kit.ramp_at(ramp, min(1.0, (y - top) / 70.0), x, y))
    if GOD_ON:  # Run 19 (the B2 critic: 2 twice): no dead god on the far shore
        _haze_piece(cv, "pl19_god_ribs_0", 860, G - 62 - 70, 0.45, crop=(0, 0, 128, 96))
        _haze_piece(cv, "pl19_god_skull_3", 1010, G - 38 - 64, 0.5, crop=(0, 0, 128, 96))
        _haze_piece(cv, "pl19_god_ribs_2", 160, G - 62 - 60, 0.35, crop=(0, 0, 128, 92), flip=True)
    # cut the sky away again: keep only what is the land and the god (rows from the highest ridge / piece down)
    out = Canvas(W, H)
    ridge = [H] * W
    for x in range(W):
        for y in range(0, G + 12):
            p = cv.get(x, y)
            q = sky.getpixel((min(703, x // 2), max(0, min(299, 300 - (G - 30 - y)))))
            if p[:3] != q[:3]:
                ridge[x] = min(ridge[x], y)
        for y in range(ridge[x], G + 12):
            out.put(x, y, cv.get(x, y))
    return out


def bottom() -> Canvas:
    cv = Canvas(W, H)
    rng = random.Random(1919)
    # the lake (Run 19, the lead: "a hard-edged dithered pink rectangle"): an organic shoreline (its edge wanders with two slow waves and
    # breaks into a few stones), its far edge under the far ridge's foot; the surface reads as liquid: the dawn sky's own colours mirrored
    # (the sky picture flipped, darkened, in hard horizontal bands), long horizontal glints that break into dashes, a darker wet band at the
    # shore, a thin mist line over its far edge. No dither fill, no straight edge.
    sky = Image.open(SHARED / "s3/far.png").convert("RGBA").crop((360, 0, 360 + 704, 300))
    top = G - 26
    rng_l = random.Random(77)
    ph = [rng_l.random() * 6.28 for _ in range(2)]
    for y in (range(top, G + 2) if LAKE else ()):  # Run 19 (the B2 critic twice: the lake read as a slab): no lake
        k = (y - top) / float(G + 2 - top)
        for x in range(0, W):
            edge = SHORE_X - int((G - y) * 0.9) + int(10 * math.sin(y / 3.0 + ph[0]) + 6 * math.sin(x / 47.0 + ph[1]))
            if x < edge:
                continue
            # the sky mirrored: the row of the sky as far over the horizon as this row is under the lake's far edge
            sr = max(0, min(299, 299 - int((y - top) * 6)))
            p = sky.getpixel((min(703, x // 2), sr))
            # Run 19 (the B2 critic: "an orange slab with a row of white dots"): dark water, the sky's colour only a faint cool mirror,
            # and a few short pale glints far apart (not a dotted row)
            dk = 0.30 - 0.10 * k
            lum = (p[0] * 0.3 + p[1] * 0.59 + p[2] * 0.11) * dk
            col = (int(lum * 0.8), int(lum * 0.78), int(lum * 1.15), 255)  # the sky's light only, its colour gone: dark cool water
            if x < edge + 3:
                col = c("yard_02")  # the wet dark lip where it meets the stones
            elif y % 7 == 2 and (x * 13 + y * 7) % 97 < 6 and k < 0.6:
                col = c("dream_06")  # a rare short glint
            cv.put(x, y, col)
    # (Run 19, the B2 critic: no mist line: its dashes read as a row of white dots)
    # a few stones breaking the shoreline
    for sx, sy, w in ((SHORE_X - 6, G - 4, 7), (SHORE_X + 30, G - 2, 5), (SHORE_X + 62, G - 1, 4)):
        for yy in range(3):
            for xx in range(w - yy):
                cv.put(sx + xx, sy + yy, c("yard_05") if yy == 0 else c("yard_02"))
    # snap the lake back to the palette (its mirrored sky colours were darkened by hand)
    reg = cv.im.crop((SHORE_X - 120, top - 4, W, G + 3))
    cv.paste(kit.snap(reg), SHORE_X - 120, top - 4)
    # the near ribs: three great bones out of the shore and the lake, shaded, two broken (no rods)
    # (Run 19: the PixelLab rib arches, hazed a little into the dawn: the nearer, the stronger; one breaks off over the lake)
    for name, x, k, flip in ((("pl19_rib_arch_0", 250, 0.72, False), ("pl19_rib_arch_2", 830, 0.78, True), ("pl19_rib_arch_1", 1040, 0.55, False))
                             if GOD_ON else ()):  # Run 19 (the B2 critic: the smooth rib arches read as flat tubes; the god is gone): none
        src = kit.load_piece(name)
        src = src.crop(src.getbbox())
        if flip:
            src = src.transpose(Image.FLIP_LEFT_RIGHT)
        src = kit.snap(src, gain=0.5 + 0.1 * k, warm=0.04)  # under the fighters' values: bone in the dawn's shadow
        cv.paste(src, x, G + 4 - src.height)
    # the shore: dark stone lit along its top by the dawn, noise-textured, Ichor stains (dark amber pools with a glint), pebbles
    # (Run 19: a PixelLab lakeshore strip, its sky row cut off, tiled with every other copy mirrored, then its last rows going on down darker)
    strip = kit.load_piece("pl19_shore_0").crop((0, 10, 128, 64))
    strip = kit.snap(strip, gain=0.82)
    k = 0
    for x in range(0, W, 128):
        cv.paste(strip if k % 2 == 0 else strip.transpose(Image.FLIP_LEFT_RIGHT), x, G - 3)
        k += 1
    # Run 19 (the B3 joins pass: the 2x medium shot at the kill framed the shore low and showed ~170 flat rows under it, "the black lower
    # third"): under the strip the shore goes on toward us as more of the same stones in bands, each band the strip's own stony rows
    # shifted sideways and a step darker (never one flat colour), with half-buried rubble and Ichor seeps; a slow fall to dark only at
    # the very bottom.
    # cobbles: a Voronoi of stones (each a flat dark stone colour, its upper-left rim one step lighter, joints the darkest), the stones
    # growing toward us and the colours stepping darker every 40 rows; nothing flat, nothing striped
    cols = sorted({strip.getpixel((x, y))[:3] for x in range(128) for y in range(strip.height) if strip.getpixel((x, y))[3] == 255},
                  key=lambda q: q[0] * 0.3 + q[1] * 0.59 + q[2] * 0.11)
    dark = [q + (255,) for q in cols[:7]]
    y0 = G - 3 + strip.height - 14  # over the strip's own dark falloff: no seam where it ends
    rr = random.Random(562)
    pts = []
    yy = y0 - 6
    while yy < H + 20:
        step = 9 + (yy - y0) // 14
        xx = rr.randrange(0, step)
        while xx < W + 20:
            pts.append((xx + rr.randrange(-3, 4), yy + rr.randrange(-2, 3), rr.randrange(0, 3)))
            xx += step + rr.randrange(-2, 3)
        yy += max(6, int(step * 0.7))
    pa = np.array([(p[0], p[1]) for p in pts], dtype=float)
    for y in range(y0, H):
        cand = np.nonzero(np.abs(pa[:, 1] - y) < 40)[0]
        sub = pa[cand]
        depth = min(2, (y - y0) // 50)
        for x in range(W):
            d = (sub[:, 0] - x) ** 2 + ((sub[:, 1] - y) * 1.4) ** 2
            o = np.argsort(d)[:2]
            i0 = cand[o[0]]
            gap = math.sqrt(d[o[1]]) - math.sqrt(d[o[0]])
            if gap < 1.2:
                q = dark[0]  # the joint
            else:
                tone = pts[i0][2]
                base = max(1, min(len(dark) - 2, 3 - depth + tone // 2))
                lit = (x - pts[i0][0]) + (y - pts[i0][1]) * 1.4 < -4 and gap < 3.0  # the upper-left rim
                q = dark[min(len(dark) - 1, base + 1)] if lit else dark[base]
            cv.put(x, y, q)
    for name, x, yy, g in (("pl19_rubble_9", 120, G + 92, 0.5), ("pl19_rubble_1", 520, G + 120, 0.46), ("pl19_rubble_13", 760, G + 84, 0.52),
                           ("pl19_rubble_5", 1010, G + 140, 0.44)):
        im = kit.load_piece(name)
        im = kit.snap(im.crop(im.getbbox()), gain=g)
        cv.paste(im, x - im.width // 2, yy)
    for (sx, sy, ln) in ((300, G + 8, 40), (860, G + 8, 56), (1060, G + 8, 30), (470, G + 8, 22)):  # Ichor seeping down from the pools
        rr = random.Random(sx)
        x = sx
        for yy in range(sy, sy + ln):
            x += rr.choice((-1, 0, 0, 1))
            cv.put(x, yy, c("ichor_1") if yy < sy + ln * 0.6 else c("yard_04"))
    for (sx, sw) in ((300, 46), (470, 30), (860, 60), (1060, 38)):
        for y in range(G + 3, G + 8):
            hw = int(sw * (1 - abs(y - (G + 5)) / 3.5))
            for x in range(sx - hw, sx + hw):
                cv.put(x, y, c("ichor_1") if y > G + 3 else c("yard_09"))
    for _ in range(140):
        x, y = rng.randrange(0, W), rng.randrange(G + 4, H - 4)
        cv.put(x, y, c("yard_04"))
        cv.put(x + 1, y, c("gate_01"))
    # thrown masonry on the shore (PixelLab rubble, darker toward us)
    for name, x in (("pl19_rubble_5", 210), ("pl19_rubble_13", 600), ("pl19_rubble_1", 905), ("pl19_rubble_9", 1120)):
        im = kit.load_piece(name)
        im = kit.snap(im.crop(im.getbbox()), gain=0.72)
        cv.paste(im, x - im.width // 2, G - im.height + 6)
    # (Run 19: no landing slab: the lead read it as a flat rectangle; he lands on the shore's stones)
    return cv


def ride() -> list[Path]:
    """THE RIDE (lane B's res://art/arenas/ride/dawn, screen-space panorama): the dawn sky, then two ranks of the cloud sea (the Fall's own
    PixelLab cloud pieces, sky.py's way), tiled sideways, rushing past (drift) and lifting with the plunge (rise)."""
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r18"))
    import sky as skymod  # noqa: E402
    out = [_save(_crop(3, 200, 704), "ride/dawn/00_sky.png", ["the shared dawn sky (tools/r18/sky.py), cropped"])]
    for rel, k, rows, y0 in (("ride/dawn/10_sea_far.png", 0.85, 3, 0), ("ride/dawn/20_sea_near.png", 1.0, 4, 0)):
        cv = Canvas(800, 120 + rows * 26)
        for r in range(rows):
            sea = skymod._pc("pl_cloud_sea", 3, k - r * 0.06)
            off = (r * 137 + (40 if k < 1 else 0)) % 400
            for x in range(-off, cv.w, 400):
                cv.paste(sea, x, y0 + r * 26)
        # below the rows the sea's own shadow (no sky shows through the bottom)
        body = c("dream_04") if k < 1 else c("dream_03")
        for y in range(y0 + rows * 26 + 40, cv.h):
            for x in range(cv.w):
                if not cv.get(x, y)[3]:
                    cv.put(x, y, body)
        out.append(_save(cv, rel, ["pl_cloud_sea (snapped, tools/r18/sky.py)"]))
    # 25 the streak clouds (lane B: the ride's 2x close-up showed only the dark top of the sky): thin near wisps rushing past, flat
    # steps (a lit top edge, a body, a shadowed underside), long and broken, spread over the whole height so any 2x window crosses some
    rng = random.Random(2525)
    st = Canvas(800, 260)
    for i in range(11):
        y = 14 + i * 22 + rng.randrange(-5, 6)
        ln = rng.randrange(120, 200)
        x = rng.randrange(0, 800 - ln)  # never split by the tile's edge (art checks: no detached piece under 400 px)
        th = rng.choice((5, 6, 7))
        ph = rng.random() * 6.28
        for dx in range(ln):
            t = dx / ln
            top = round(th * math.sin(math.pi * t) ** 0.6 + 1.6 * math.sin(dx / 3.1 + ph) * math.sin(math.pi * t))  # puffy upper edge
            bot = max(1, round(0.5 * th * math.sin(math.pi * t) ** 0.8))
            if top < 1:
                continue
            xx = (x + dx) % 800
            for yy in range(-top, bot + 1):
                col = c("dream_06") if yy == -top else (c("dream_04") if yy < bot - 1 else c("dream_03"))
                st.put(xx, y + yy, col)
    out.append(_save(st, "ride/dawn/25_streak_clouds.png", ["code: streak clouds in the dawn ramp"]))
    import json
    (ROOT / "art/arenas/ride/dawn/layers.json").write_text(json.dumps({"_about": "Run 19 lane C (tools/r19/ending_world.py): the ride's panorama for lane B's CinemaBackdrop",
        "layers": [{"file": "00_sky.png", "parallax": 0.04, "x": -16, "y": -10, "tile_x": False, "drift": 0.0, "rise": 0.15},
                   {"file": "10_sea_far.png", "parallax": 0.15, "x": 0, "y": 238, "tile_x": True, "drift": -0.6, "rise": 0.55},
                   {"file": "20_sea_near.png", "parallax": 0.3, "x": 0, "y": 262, "tile_x": True, "drift": -1.6, "rise": 1.0},
                   {"file": "25_streak_clouds.png", "parallax": 0.6, "x": 0, "y": 40, "tile_x": True, "drift": -6.0, "rise": 1.4}]}, indent=1),
        encoding="utf-8", newline="\n")
    return out


def sun() -> Image.Image:
    """The spare's first sun (the B1 critic: "the spare ending's light never changes"): a disc low over the lake, its rim warm, its glow a
    wide ordered-dither falloff (light, not a hard dome), 200 x 120; the sun set only."""
    W2, H2 = 200, 120
    cv = Canvas(W2, H2)
    cx, cy, r = 100, 96, 15
    for y in range(H2):
        for x in range(W2):
            d = math.hypot(x - cx, (y - cy) * 1.15)
            if d <= r:
                cv.put(x, y, c("yard_10") if d > r - 2 else (255, 236, 190, 255))
            elif d < r + 70:
                f = (1.0 - (d - r) / 70.0) ** 1.8  # Run 19: flat steps (no dither: 2x dot blocks), a 1 px broken edge on each
                if f > 0.5:  # hard steps only (a broken edge read as a gold dotted row in the walkthrough's check)
                    cv.put(x, y, c("yard_10"))
                elif f > 0.22:
                    cv.put(x, y, c("yard_09"))
    return cv.im


def academy() -> Image.Image:
    """The academy far above in the storm (the kill's walk away goes toward it): the far sky's castle silhouette (the PixelLab pl_spires,
    its castle only, as tools/r18/sky.py cuts it), darker, on a rock underside (pl19_island_under_1), a storm silhouette."""
    sp = kit.load_piece("pl_spires").crop((50, 4, 136, 86))
    px = sp.load()
    for y in range(sp.height):
        for x in range(sp.width):
            p = px[x, y]
            if p[3] and kit._lum(p) > 0.30:
                px[x, y] = (0, 0, 0, 0)
    sp = kit.load_piece_img(sp, keep_largest=True)
    sp = kit.recolour(sp, ["ink", "gate_01", "gate_01", "yard_01"], lo=0.05, hi=0.95)
    under = kit.snap(kit.load_piece("pl19_island_under_1").crop((19, 12, 109, 64)), gain=0.35)
    cv = Canvas(120, 150)
    cv.paste(under, 15, 70)
    cv.paste(sp, 17, 70 - sp.height + 8)
    im = cv.im
    return im.crop(im.getbbox())


def bottom_sets() -> list[Path]:
    """THE BOTTOM (lane B's res://art/arenas/bottom/<dawn|storm|sun>): the sky (screen space), the far ranges and the dead god (parallax
    0.6), the shore (1.0, bottom.png's frame: the shore line at y 562); the storm adds the academy high on the left in the storm."""
    import json
    out = []
    far = far_layer()
    ground = bottom()
    skies = {"dawn": _crop(3, 360), "storm": _crop(0, 360, gain=0.72, warm=-0.1), "sun": _crop(3, 360, gain=1.12, warm=0.12)}
    for v in ("dawn", "storm", "sun"):
        out.append(_save(skies[v], "bottom/%s/00_sky.png" % v, ["the shared far sky (tools/r18/sky.py, tools/r19/dead_god.py), cropped"]))
        out.append(_save(_grade(far, v), "bottom/%s/10_far.png" % v, ["code: ranges", "pl19_god_ribs_0", "pl19_god_ribs_2", "pl19_god_skull_3"]))
        out.append(_save(_grade(ground, v), "bottom/%s/30_ground.png" % v, ["code: ribs, lake, shore", "pl19_rubble_1", "pl19_rubble_5",
                                                                          "pl19_rubble_9", "pl19_rubble_13"]))
        layers = [{"file": "00_sky.png", "parallax": 0.05, "x": -16, "y": -43, "tile_x": False},
                  {"file": "10_far.png", "parallax": 0.6, "x": -104, "y": -120, "tile_x": False},
                  {"file": "30_ground.png", "parallax": 1.0, "x": 0, "y": 0, "tile_x": False}]
        if v == "sun":
            out.append(_save(sun(), "bottom/sun/02_sun.png", ["code: the first sun, a disc with a dithered glow"]))
            layers.insert(1, {"file": "02_sun.png", "parallax": 0.08, "x": 380, "y": 128, "tile_x": False})
        if v == "storm":
            out.append(_save(academy(), "bottom/storm/05_academy.png", ["pl_spires (castle only)", "pl19_island_under_1"]))
            layers.insert(1, {"file": "05_academy.png", "parallax": 0.1, "x": 40, "y": 18, "tile_x": False})
        (OUT / v / "layers.json").write_text(json.dumps({"_about": "Run 19 lane C (tools/r19/ending_world.py): the Bottom for lane B's CinemaBackdrop; the shore at stage y 562",
                                                          "layers": layers}, indent=1), encoding="utf-8", newline="\n")
    return out


def main() -> None:
    # Run 19 (lane B: ordered dither reads as 2 px dot blocks in whole-frame 2x): every ramp in the ending's world in flat steps
    orig = kit.ramp_at
    kit.ramp_at = lambda ramp, v, x=0, y=0, dither=True: orig(ramp, v, x, y, False)
    for p in ride() + bottom_sets():
        print("wrote", p)
    # the fallback picture (no layer folder): the far and the ground together
    comb = Canvas(W, H)
    comb.paste(far_layer().im, 0, 0)
    comb.paste(bottom().im, 0, 0)
    p = ROOT / "art/arenas/fall/ground/bottom.png"
    comb.save(p)
    kit.record(p, "tools/r19/ending_world.py", ["code: ranges, ribs, lake, shore", "pl19_god_ribs_0", "pl19_god_ribs_2", "pl19_god_skull_3",
                                                 "pl19_rubble_1", "pl19_rubble_5", "pl19_rubble_9", "pl19_rubble_13"])
    print("wrote", p)


if __name__ == "__main__":
    main()
