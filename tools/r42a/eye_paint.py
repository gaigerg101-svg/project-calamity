"""Run 42 A: the Warden's Eye arena's art, painted from the layout's own polygons (collision and picture are one shape) and from our own kept pictures. All whole pixels, alpha 0/255, palette tones.
  play_00..03.png  the world-locked play picture (640 x 520 per chunk, scroll 1.0): the rampart behind the trench (revetment, sandbag crown, gun ports), the Ichor pipe, the mast's lattice (the kept derrick of
                   mid_b, graded to night), the gantry, the earth (wl_paint.paint_earth: the same ground as the Wasteland's)
  far.png          the night sky + the Fortress (sky_far.png of Run 31 mapped to the master palette's night ramp), 792 x 336
  pile_<state>.png 64 x 72 cover piles (0 intact, 1 sagging and smoking, 2 rubble), valve.png, gate_0.png / gate_1.png, mud.png: sprites the arena node places and swaps (lane E asks for the state).
Run through tools/r42a/eye_build.py --paint."""
from __future__ import annotations

import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "r41b"))
import wl_paint as P  # noqa: E402
from wl_lib import world_polys, CH  # noqa: E402

H = 520
OUT_DIR = "art/arenas/wasteland/eye42"
RIM_Y = 210  # the rampart's top (the sandbag crown's top row)
FLOOR = 336
INK = P.hx("#0b0912")
NIGHT = P.hx("#1a1526")
DUSK = P.hx("#2e2742")
CLOTH = P.hx("#4a4166")
LAV = P.hx("#766c98")
AMBER = P.hx("#8a4410")  # dim amber: below danger, never crimson
AMBER_HI = P.hx("#bf5700")
E = P.E
TIM = P.TIM
BAY = P.BAY
hn = P.hn


def put(img, x, y, c):
    P.put(img, int(x), int(y), c)


def rect(img, x0, y0, x1, y1, c):
    P.draw_rect(img, int(x0), int(y0), int(x1), int(y1), c)


def night_tone(rgb: np.ndarray) -> np.ndarray:
    """Map a dusk picture to the master palette's night ramp: by luma, six steps (the picture's own dither carries the gradation); a warm pixel keeps a small warm lift."""
    ramp = np.array([INK, NIGHT, P.hx("#231c33"), DUSK, P.hx("#3a3355"), CLOTH, P.hx("#5a5078"), LAV], np.uint8)
    f = rgb.astype(np.float32)
    lum = (0.299 * f[..., 0] + 0.587 * f[..., 1] + 0.114 * f[..., 2]) / 255.0
    lo, hi = np.percentile(lum, 1), np.percentile(lum, 99)
    n = np.clip((lum - lo) / max(hi - lo, 1e-3), 0, 1) ** 1.25
    idx = np.clip(np.floor(n * 6.0 + 0.5), 0, 6).astype(np.int32)  # the brightest step (LAV) is left for the Fortress's rim only
    out = ramp[idx].copy()
    warm = (f[..., 0] - f[..., 2]) > 38
    out[warm & (idx >= 3)] = np.array([P.hx("#4b3a52")] * 1, np.uint8)[0]
    return out


def make_far(root: str) -> Image.Image:
    src = Image.open(os.path.join(root, "art/arenas/wasteland/sky_far.png")).convert("RGBA")
    a = np.array(src)
    out = np.zeros_like(a)
    out[..., :3] = night_tone(a[..., :3])
    out[..., 3] = 255
    return Image.fromarray(out, "RGBA")


def derrick(root: str) -> np.ndarray:
    """The kit's derrick lattice (mid_b: 75 x 135 px from its crown to above the hut), graded to night: our own kept picture, nothing drawn from a mock-up."""
    im = np.array(Image.open(os.path.join(root, "art/arenas/wasteland/mid_b.png")).convert("RGBA"))
    sub = im[30 + 13:30 + 148, 100 + 12:100 + 98].copy()
    solid = sub[..., 3] > 0
    f = sub[..., :3].astype(np.float32)
    lum = (0.299 * f[..., 0] + 0.587 * f[..., 1] + 0.114 * f[..., 2]) / 255.0
    ramp = np.array([INK, NIGHT, P.hx("#231c33"), DUSK, P.hx("#3a3355"), CLOTH], np.uint8)
    idx = np.clip(np.floor((lum / max(lum[solid].max(), 1e-3)) ** 1.15 * 4.0 + 0.5), 0, 4).astype(np.int32)  # the brightest step (#3a3355) is as light as the rampart's best, never lighter
    sub[..., :3] = ramp[idx]
    sub[..., 3] = np.where(solid, 255, 0)
    return sub


def rampart(img: np.ndarray, root: str) -> None:
    """The earthwork behind the trench: x 330-1620, crown at RIM_Y, a revetment of timber posts and plank courses over mottled earth in shadow, the sandbag crown, the gun ports."""
    h, w = img.shape[:2]
    x0, x1 = 320, 1625
    prof = np.full(w, h, np.int32)
    for x in range(x0, x1):
        if x < 400:
            top = int(RIM_Y + (400 - x) * 0.44)
        elif x > 1560:
            top = int(RIM_Y + (x - 1560) * 0.6)
        else:
            top = RIM_Y
        top += int(hn(np.array([x // 7]), np.array([2]), 77)[0] * 5) - 2 if RIM_Y < top else 0
        prof[x] = top
    ys, xs = np.mgrid[0:h, 0:w]
    for x in range(x0, x1):
        t = int(prof[x])
        for y in range(t, 470):
            d = y - t
            n = hn(np.array([x // 3]), np.array([y // 2]), 91)[0]
            pan = hn(np.array([(x - 352) // 64]), np.array([5]), 61)[0]  # each bay between two posts has its own tone and a board seam every 6 px
            seam = 1.0 if ((x - 352) % 6 == 0 and 14 < d < 150) else 0.0
            tone = 2.2 - min(1.4, d / 90.0) + (n - 0.5) * 0.7 + (pan - 0.5) * 0.9 - seam * 0.9
            idx = int(max(0, min(4, np.floor(tone + float(BAY[y % 4, x % 4]) * 0.999))))
            col = [INK, NIGHT, P.hx("#241f2e"), P.hx("#2c2638"), P.hx("#3a3048")][idx]
            put(img, x, y, col)
    # timber revetment: posts every 64 px with two plank courses between
    for px in range(352, x1 - 8, 64):
        for y in range(int(prof[px]) + 14, 470):
            for dx in range(6):
                c = TIM[0] if dx in (0, 5) else (TIM[1] if dx < 3 else P.hx("#2a241c"))
                put(img, px + dx, y, np.array([max(0, int(v * 0.62)) for v in c], np.uint8))
    for yy in (RIM_Y + 46, RIM_Y + 92):
        for x in range(x0 + 12, x1 - 6):
            if prof[x] + 20 < yy:
                for k in range(4):
                    c = TIM[0] if k in (0, 3) else (P.hx("#3a3026") if k == 1 else P.hx("#2a241c"))
                    put(img, x, yy + k, np.array([max(0, int(v * 0.8)) for v in c], np.uint8))
    # the sandbag crown (the lead's note, head 1: one bag repeated in a flat row): our own bag drawing in three sizes, laid in two courses where the work is high and one where it slumped, a height step at x 900
    # and x 1330, two slumped gaps showing the earth, a bag fallen on the lip, no two neighbours alike
    rng = np.random.RandomState(42)
    x = x0 + 4
    k = 0
    while x < x1 - 26:
        wb = int(rng.choice([22, 26, 30]))
        hb = int(rng.choice([12, 14, 15]))
        slump = (700 < x < 760) or (1390 < x < 1450)
        step = 0 if (x < 900 or 1330 < x) else -5  # the middle of the crown stands 5 px higher
        if slump:
            x += wb + 14  # a gap: the earth shows, a couple of bags lie broken on the slope below
            bag(img, x - wb - 2, int(prof[min(x, w - 1)]) + 6, 22, 12, k, shade=0.6, crown=True)
            k += 1
            continue
        top = int(prof[min(x + 10, w - 1)]) + step
        bag(img, x, top, wb, hb, k, shade=0.6, crown=True)
        if rng.rand() < 0.6 and step == 0 or step < 0:  # a second course on the high work, offset by half a bag
            bag(img, x + wb // 2, top - hb + 3, int(rng.choice([22, 26])), 13, k + 1, shade=0.6, crown=True)
        x += wb - 2 + int(rng.randint(-1, 3))
        k += 1
    bag(img, 1210, int(prof[1210]) - 2, 24, 12, 2, shade=0.55, crown=True)  # a fallen bag on the lip
    # gun ports (E's four: dark slots under a timber lintel)
    for (gx, gy) in ((400, 224), (640, 224), (1280, 224), (1520, 224)):
        rect(img, gx - 15, gy - 5, gx + 15, gy + 19, INK)
        rect(img, gx - 13, gy - 3, gx + 13, gy + 17, P.hx("#120f1c"))
        rect(img, gx - 17, gy - 8, gx + 17, gy - 5, np.array([max(0, int(v * 0.8)) for v in TIM[1]], np.uint8))
        rect(img, gx - 17, gy - 8, gx + 17, gy - 7, TIM[2] * 0 + np.array([max(0, int(v * 0.8)) for v in TIM[3]], np.uint8))
        rect(img, gx - 17, gy + 19, gx + 17, gy + 21, INK)


def mast(img: np.ndarray, root: str) -> None:
    """The mast (the lead's notes on head 1: it read as a pale ghost behind the crown and the cage as a window floating in the sky): ONE tower standing in the trench in front of the crown, from the floor to the
    lamp room. The kit derrick's lattice (graded to the night ramp, never paler than the rampart) is stacked to fill y 150-336 (its lower band repeated), a steel collar and four struts join it to the lamp
    room, whose cage has a roof, a ring for the lens and a base plate. The Eye's own drawing sits in the ring (lane E)."""
    d = derrick(root)
    cx = 960
    dh, dw = d.shape[:2]
    top_y = 150
    floor_y = 336
    need = floor_y - top_y
    band = d[90:dh]  # the lattice's lower band, repeated
    rows = [d]
    h_now = dh
    while h_now < need:
        rows.append(band[: min(band.shape[0], need - h_now)])
        h_now += rows[-1].shape[0]
    tower = np.concatenate(rows, axis=0)[:need]
    # widen toward the foot: the tower is stacked straight, so add two splayed foot legs below the stacked part
    P.blit(img, Image.fromarray(tower, "RGBA"), cx - dw // 2, top_y)
    for sgn in (-1, 1):  # splayed legs and a foot plate at the floor, front plane
        for t in range(0, 44):
            lx = cx + sgn * (dw // 2 - 4 + t // 3)
            for dx in range(5):
                c = [INK, P.hx("#1a1526"), P.hx("#2a2338"), P.hx("#2a2338"), INK][dx]
                put(img, lx + dx - 2, floor_y - 44 + t, c)
    rect(img, cx - dw // 2 - 12, floor_y - 5, cx + dw // 2 + 12, floor_y - 1, INK)
    rect(img, cx - dw // 2 - 12, floor_y - 5, cx + dw // 2 + 12, floor_y - 4, P.hx("#3a3355"))
    # the collar and four struts from the lamp room's base to the lattice's crown (solid, 3 px)
    rect(img, cx - 40, 144, cx + 40, 152, INK)
    rect(img, cx - 38, 145, cx + 38, 150, P.hx("#2a2338"))
    rect(img, cx - 38, 145, cx + 38, 146, P.hx("#4a4166"))
    for (ax, bx) in ((-52, -24), (52, 24), (-30, -14), (30, 14)):
        for t in range(0, 12):
            xx = cx + ax + (bx - ax) * t // 12
            for dx in range(3):
                put(img, xx + dx, 134 + t, P.hx("#2a2338") if dx == 1 else INK)
    # the lamp room: base plate, a cage of ribs, a roof with a finial, a ring for the lens
    rect(img, 900, 138, 1020, 146, INK)
    rect(img, 902, 139, 1018, 144, P.hx("#2a2338"))
    rect(img, 902, 139, 1018, 141, P.hx("#4a4166"))
    rect(img, 904, 64, 1016, 140, INK)
    rect(img, 906, 66, 1014, 138, P.hx("#1a1526"))
    for rx in (906, 934, 982, 1008):  # ribs
        rect(img, rx, 66, rx + 6, 138, P.hx("#2a2338"))
        rect(img, rx, 66, rx + 2, 138, P.hx("#3a3355"))
    for ry in (68, 102, 134):  # bands with rivets
        rect(img, 906, ry, 1014, ry + 4, P.hx("#2a2338"))
        rect(img, 906, ry, 1014, ry + 1, P.hx("#4a4166"))
        for rx in range(912, 1012, 14):
            rect(img, rx, ry + 2, rx + 2, ry + 4, P.hx("#3a3355"))
    # the roof: a low pitched cap that overhangs the cage by 6 px, with a finial and the antenna
    for k in range(0, 18):
        rect(img, 898 + k * 2, 52 + (17 - k), 1022 - k * 2, 53 + (17 - k), P.hx("#2a2338") if k % 6 else P.hx("#3a3355"))
    rect(img, 896, 66, 1024, 70, INK)
    rect(img, 896, 66, 1024, 68, P.hx("#4a4166"))
    for ax in (959, 960, 961):
        for y in range(36, 56):
            put(img, ax, y, P.hx("#3a3355") if ax == 959 else (INK if ax == 961 else P.hx("#2a2338")))
    # the lens ring: an iron ring (inner radius 38, 4 px thick) centred on the lens (960, 104): the Eye sits in it
    for ang in range(0, 360, 2):
        for rr in (39, 40, 41, 42):
            xx = int(round(960 + np.cos(np.radians(ang)) * rr))
            yy = int(round(104 + np.sin(np.radians(ang)) * rr * 0.92))
            put(img, xx, yy, P.hx("#4a4166") if (rr == 39 and ang > 180) else (INK if rr == 42 else P.hx("#2a2338")))
    # guy cables from the antenna to the crown, a solid 1 px line with a sag
    for end in (700, 1220):
        n = abs(end - 960)
        for k in range(n):
            t = k / n
            xx = 960 + (end - 960) * t
            yy = 40 + (RIM_Y - 14 - 40) * (t ** 0.8) - 6.0 * np.sin(np.pi * t)
            put(img, xx, yy, P.hx("#2e2742"))


def pipe(img: np.ndarray, root: str) -> None:
    """The Ichor pipe along the trench's back wall at y 308-332: a cast-iron tube (lit top, shadowed belly), flanges every 96 px with a dim amber seam, a bulge at each burst spot (x 440, 1480), trestles over the
    two pits. Back plane: no collider."""
    y0, y1 = 308, 332
    for x in range(320, 1601):
        for y in range(y0, y1):
            t = (y - y0) / (y1 - y0 - 1)
            k = 6 if t < 0.1 else (5 if t < 0.2 else (4 if t < 0.36 else (3 if t < 0.64 else (2 if t < 0.88 else 1))))
            n = hn(np.array([x // 5]), np.array([y]), 99)[0]
            c = [INK, NIGHT, P.hx("#241f2e"), P.hx("#2c2638"), P.hx("#3a3048"), CLOTH, P.hx("#5a5078")][k]
            if n > 0.93 and k < 5:
                c = P.hx("#3a3048")
            put(img, x, y, c)
    for fx in range(352, 1600, 96):
        for y in range(y0 - 3, y1 + 3):
            for dx in range(7):
                c = INK if dx in (0, 6) or y in (y0 - 3, y1 + 2) else (P.hx("#4a4166") if dx < 3 else P.hx("#2c2638"))
                put(img, fx + dx, y, c)
        for y in range(y0 + 3, y1 - 3):  # the seam: dim amber, three pixels wide with a darker edge (a light source for lane L, below danger)
            put(img, fx + 2, y, P.hx("#6b4230"))
            put(img, fx + 3, y, AMBER_HI if y % 5 == 0 else AMBER)
            put(img, fx + 4, y, P.hx("#6b4230"))
    for bx in (440, 1480):  # the burst spots: the tube swells and its seams crack (amber, never crimson: crimson is the Eye's tell)
        for dx in range(-26, 27):
            sw = int(6 * (1 - (abs(dx) / 26.0) ** 2))
            for y in range(y0 - sw, y0):
                put(img, bx + dx, y, P.hx("#3a3048") if y == y0 - sw else P.hx("#2c2638"))
            for y in range(y1, y1 + sw):
                put(img, bx + dx, y, P.hx("#1a1526"))
        for k in range(10):
            put(img, bx - 9 + k * 2, y0 + 6 + (k % 3) * 5, AMBER)
            put(img, bx - 8 + k * 2, y0 + 7 + (k % 3) * 5, P.hx("#6b4230"))
    for (pa, pb) in ((480, 623), (1301, 1442)):  # trestles at both lips of each pit
        for tx in (pa - 10, pb + 2):
            for y in range(y1 + 3, FLOOR):
                for dx in range(6):
                    put(img, tx + dx, y, TIM[0] if dx in (0, 5) else (P.hx("#3a3026") if dx < 3 else P.hx("#2a241c")))


def gantry(img: np.ndarray) -> None:
    """The catwalk at y 184 (x 700-1220): a plank deck (the collider's top is its first row), a rail on its back edge, two timber trestles with X braces down to the floor, a hanging cable. Front-plane
    timber in the Wasteland's kit tones, darkened for the night."""
    x0, x1, y = 700, 1220, 184
    dk = lambda c, k=0.72: np.array([int(v * k) for v in c], np.uint8)
    for tx in (716, 1196):
        for yy in range(y + 10, FLOOR):
            for dx in range(9):
                c = TIM[0] if dx in (0, 8) else (TIM[2] if dx < 3 else TIM[1])
                put(img, tx + dx, yy, dk(c))
        for (ya, yb) in ((y + 14, 300), (300, y + 14)):
            for xx in range(tx + 9, tx + 70):
                t = (xx - tx - 9) / 60.0
                yc = int(round(ya + (yb - ya) * min(1.0, t)))
                for k in range(3):
                    put(img, xx, yc + k, dk(TIM[1] if k == 1 else TIM[0]))
    for tx in (716, 1196):  # the second post of each trestle (mirror side) so each stands on two legs
        px = tx + (60 if tx < 960 else -60)
        for yy in range(y + 10, FLOOR):
            for dx in range(9):
                c = TIM[0] if dx in (0, 8) else (TIM[2] if dx < 3 else TIM[1])
                put(img, px + dx, yy, dk(c))
    for yy in range(y, y + 10):  # the deck
        kk = TIM[3] if yy == y else (TIM[0] if yy in (y + 9, y + 5) else (TIM[2] if yy < y + 5 else TIM[1]))
        rect(img, x0, yy, x1, yy + 1, dk(kk))
    for sx in range(x0 + 22, x1 - 6, 22):
        rect(img, sx, y + 1, sx + 1, y + 5, dk(TIM[0]))
    for sx in range(x0 + 33, x1 - 6, 28):
        rect(img, sx, y + 6, sx + 1, y + 9, dk(TIM[0]))
    rect(img, x0 - 1, y - 1, x1 + 1, y, P.OUTLINE)
    for bx in range(x0 + 6, x1 - 8, 88):
        rect(img, bx, y + 2, bx + 2, y + 4, dk(P.E[8], 0.6))
    for px in range(x0 + 4, x1, 82):  # the rail: posts and a top rail, back plane
        for yy in range(y - 26, y):
            put(img, px, yy, dk(TIM[1]))
            put(img, px + 1, yy, dk(TIM[0]))
    for xx in range(x0 + 4, x1):
        put(img, xx, y - 26, dk(TIM[2]))
        put(img, xx, y - 25, dk(TIM[0]))


def trench_floor(earth: np.ndarray, solid: np.ndarray) -> None:
    """The trench's floor (x 320-1600 between and outside the pits): a darker, wetter body and a duckboard walk on top (boards 20 px long with 1 px gaps, alternate tones, a few boards sunk or missing so the mud
    shows, standing-water glints, mud in the cracks): the ash cobble of the open Wasteland stays outside the trench. The pits keep the earth."""
    h, w = solid.shape
    top = np.full(w, h, np.int32)
    has = solid.any(axis=0)
    top[has] = solid.argmax(axis=0)[has]
    boards = [P.hx("#4a3c30"), P.hx("#3a3026"), P.hx("#2a241c")]
    mud = P.hx("#1a1526")
    for x in range(322, 1598):
        t = int(top[x])
        if t < 330 or t > 340:
            continue  # a pit's air or the ramps
        if (480 - 6 < x < 623 + 6) or (1301 - 6 < x < 1442 + 6):
            continue
        for y in range(t + 7, h):  # the body: darker and wetter (multiply 0.52 toward the night)
            if solid[y, x]:
                c = earth[y, x, :3].astype(np.float32) * np.array([0.52, 0.52, 0.62], np.float32)
                earth[y, x, :3] = np.clip(c, 0, 255).astype(np.uint8)
        bi = (x - 320) // 20
        missing = hn(np.array([bi]), np.array([3]), 17)[0] > 0.9
        sunk = 1 if hn(np.array([bi]), np.array([4]), 19)[0] > 0.8 else 0
        for k in range(7):
            y = t + k + sunk
            if y >= h or not solid[min(y, h - 1), x]:
                continue
            if missing:
                earth[y, x, :3] = mud if k < 4 else earth[y, x, :3]
                continue
            gap = (x - 320) % 20 == 0
            if k == 0:
                col = P.hx("#6b5a44") if not gap else INK
            elif gap or k == 6:
                col = INK
            elif k < 3:
                col = boards[bi % 3]
            else:
                col = boards[(bi + 1) % 3]
            earth[y, x, :3] = col
        if hn(np.array([x // 9]), np.array([6]), 23)[0] > 0.93 and not missing:  # a puddle glint on the boards
            earth[t, x, :3] = P.hx("#766c98")
            earth[t, min(x + 1, w - 1), :3] = P.hx("#5a5078")


def paint_play(piece, root: str) -> np.ndarray:
    w = int(piece.w)
    polys = world_polys(piece)
    solid = P.rasterize(polys, w, H)
    img = np.zeros((H, w, 4), np.uint8)
    rampart(img, root)
    mast(img, root)
    pipe(img, root)
    earth = P.paint_earth(solid)
    trench_floor(earth, solid)
    m = earth[..., 3] > 0
    img[m] = earth[m]
    gantry(img)
    return img


# ------------------------------------------------------------------------------------------------ sprites
def bag(img, x, y, w, h, tone=0, rng=None, shade=1.0, crown=False):
    """One sandbag: a plump ellipse (flatter underneath, a pinched tie at one end), lit on its upper-left arc, shaded underneath, an outline in the pile's dark, a stitched seam. Whole pixels."""
    sc = (lambda c: np.array([int(v * shade) for v in c], np.uint8)) if shade != 1.0 else (lambda c: c)
    base = sc([P.hx("#5c4d3c"), P.hx("#4a3c30"), P.hx("#54463a")][tone % 3])
    lit = sc(P.hx("#7a6a52"))
    mid_lit = sc(P.hx("#6b5a44"))
    dark = sc(P.hx("#3a3026"))
    dark2 = sc(P.hx("#2a241c"))
    if crown:  # the crown stays in the rampart's night values (violet-grey with a warm bag in four), never the brightest thing in the trench
        base = [P.hx("#352e44"), P.hx("#3b3246"), P.hx("#332b3a"), P.hx("#3a3034")][tone % 4]
        lit = P.hx("#4e4562")
        mid_lit = P.hx("#443b56")
        dark = P.hx("#2a2335")
        dark2 = P.hx("#1a1526")
    a, b = w / 2.0, h / 2.0
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0 + 0.3
    for yy in range(h):
        for xx in range(w):
            ex = (xx - cx) / a
            ey = (yy - cy) / b
            r = ex * ex + ey * ey
            if yy > cy:
                r = ex * ex + (ey * 0.86) ** 2  # flatter belly
            if r > 1.0:
                continue
            edge = r > 0.68
            if edge and (ex + ey) > 0.5:
                c = INK
            elif edge and (ex + ey) < -0.45:
                c = lit
            elif ey < -0.35 and ex < 0.35:
                c = mid_lit
            elif ey > 0.35:
                c = dark
            else:
                c = base
            put(img, x + xx, y + yy, c)
    for xx in range(w - 7, w - 3):  # the tied end: a pinch and a stitch
        put(img, x + xx, y + h // 2, dark2)
    put(img, x + w - 5, y + h // 2 - 2, dark2)
    put(img, x + w - 5, y + h // 2 + 2, dark2)
    for xx in range(4, w - 9, 4):
        put(img, x + xx, y + h // 2 + 1, dark)


def pile_sprite(state: int) -> np.ndarray:
    w, h = 64, 72
    img = np.zeros((h, w, 4), np.uint8)
    rows = 6 if state == 0 else 5
    bw, bh = 24, 13
    rng = np.random.RandomState(17 + state)
    if state == 2:  # rubble: a low heap (about 26 px), three loose bags, a splintered stake, spilled sand
        for k in range(3):
            bag(img, 8 + k * 17 + (k % 2) * 3, h - 12 - (k % 2) * 9, 20, 10, k)
        bag(img, 22, h - 22, 20, 10, 1)
        for xx in range(4, 60):
            top = h - 5 - int(max(0, 8 - abs(xx - 32) / 3.5))
            for yy in range(top, h):
                put(img, xx, yy, P.hx("#3a3026") if (xx + yy) % 5 else P.hx("#4a3c30"))
        for yy in range(h - 30, h - 10):
            put(img, 46, yy, TIM[1])
            put(img, 47, yy, TIM[0])
        return img
    for r in range(rows):
        y = h - (r + 1) * (bh - 2) - 2
        off = (r % 2) * 12 + (r % 3) * 3
        x = -off
        k = 0
        while x < w:
            ww = bw + ((k * 7 + r * 5) % 5) - 2
            if state == 1 and r >= rows - 2 and x > 26:  # sagging: the top two rows are gone on the right; one torn bag leans in
                x += ww - 1
                k += 1
                continue
            if x + ww > 0:
                bag(img, max(x, 0), y, min(ww, w - max(x, 0)), bh, k + r)
            x += ww - 2
            k += 1
    if state == 1:
        cut = h - 4 * (bh - 2) - 2  # the slumped part: the top rows are gone right of x 26; a solid slope of spilled sand runs from the torn bags down to the row below
        for xx in range(26, 60):
            top = cut - 2 + int((xx - 26) * 0.32)
            for yy in range(top, cut + 12):
                put(img, xx, yy, P.hx("#6b5a44") if yy == top else (P.hx("#5c4d3c") if yy < top + 5 else P.hx("#4a3c30")))
        for k in range(8):  # smoke: one solid 2 px wisp that sways as it rises from the torn bag (two greys, no dither)
            sx = 38 + int(2.2 * np.sin(k * 0.9))
            c = P.hx("#4a4166") if k < 5 else P.hx("#3a3355")
            for dx in range(2):
                for dy in range(2):
                    put(img, sx + dx, cut - 6 - k * 3 + dy, c)
    return img


def valve_sprite() -> np.ndarray:
    w = h = 28
    img = np.zeros((h, w, 4), np.uint8)
    cx = cy = 14
    iron = [INK, P.hx("#2a241c"), P.hx("#4a3c30"), P.hx("#6b4230"), P.hx("#9c6a42")]
    for ang in range(0, 360, 60):
        for r in range(2, 13):
            x = int(round(cx + np.cos(np.radians(ang + 30)) * r))
            y = int(round(cy + np.sin(np.radians(ang + 30)) * r))
            put(img, x, y, iron[2])
            put(img, x, y + 1, iron[1])
    for ang in range(0, 360, 4):  # the rim
        x = int(round(cx + np.cos(np.radians(ang)) * 12.5))
        y = int(round(cy + np.sin(np.radians(ang)) * 12.5))
        put(img, x, y, iron[3] if ang < 200 else iron[1])
        put(img, x, y + 1 if ang < 180 else y - 1, iron[0])
    for yy in range(cy - 2, cy + 3):
        for xx in range(cx - 2, cx + 3):
            put(img, xx, yy, iron[4] if (xx + yy) % 2 == 0 else iron[3])
    put(img, cx, cy, AMBER_HI)
    return img


def gate_sprite(open_: bool) -> np.ndarray:
    w, h = 40, 124
    img = np.zeros((h, w, 4), np.uint8)
    if open_:  # collapsed: a low heap and two fallen beams
        for r in range(3):
            for k in range(2):
                bag(img, 2 + k * 19 + r * 3, h - 12 - r * 10, 18, 10, k + r)
        for k in range(30):
            put(img, 4 + k, h - 4 - k // 6, TIM[1])
            put(img, 4 + k, h - 5 - k // 6, TIM[2])
        return img
    for r in range(6):  # the sandbag base
        for k in range(2):
            bag(img, 2 + k * 18 + (r % 2) * 4, h - 12 - r * 11, 18, 10, k + r)
    for (ax, bx) in ((4, 34), (34, 4)):  # crossed timbers
        for t in range(82):
            xx = int(ax + (bx - ax) * t / 82.0)
            yy = 6 + t
            for k in range(4):
                put(img, xx + k, yy, TIM[0] if k in (0, 3) else (TIM[2] if k == 1 else TIM[1]))
    for yy in range(0, 12):  # a coil of wire on top, solid 1 px loops
        for xx in range(2, 38):
            if (xx + int(3 * np.sin(yy))) % 9 == 0:
                put(img, xx, yy, P.hx("#4a3c30"))
    rect(img, 0, 0, 3, h - 66, TIM[0])
    rect(img, w - 3, 0, w, h - 66, TIM[0])
    return img


def mud_sprite() -> np.ndarray:
    """The flood film: 1280 x 14, ordered-dither steps from dark to a dim amber lip, glints (a light source for L: the Ichor)."""
    w, h = 1280, 14
    img = np.zeros((h, w, 4), np.uint8)
    ramp = [P.hx("#241f2e"), P.hx("#3b221f"), P.hx("#6b4230"), AMBER]
    for x in range(w):
        wave = int(1.4 * np.sin(x / 23.0) + 1.0 * np.sin(x / 9.0))
        top = 3 + wave
        for y in range(top, h):
            d = y - top
            t = d / max(1.0, (h - top))
            k = 3 if d == 0 else (2 if d <= 2 else (1 if t < 0.6 else 0))
            if d in (1, 2) and BAY[y % 4, x % 4] > 0.6:
                k = max(0, k - 1)
            put(img, x, y, ramp[k])
    for gx in range(30, w, 61):
        put(img, gx, 4 + int(1.4 * np.sin(gx / 23.0)), AMBER_HI)
    return img


def save_png(arr: np.ndarray, root: str, name: str) -> None:
    os.makedirs(os.path.join(root, OUT_DIR), exist_ok=True)
    Image.fromarray(arr, "RGBA").save(os.path.join(root, OUT_DIR, name))


def paint(piece, root: str) -> int:
    os.makedirs(os.path.join(root, OUT_DIR), exist_ok=True)
    img = paint_play(piece, root)
    w = int(piece.w)
    n = (w + CH - 1) // CH
    for i in range(n):
        x0, x1 = i * CH, min((i + 1) * CH, w)
        tile = np.zeros((H, CH, 4), np.uint8)
        tile[:, : x1 - x0] = img[:, x0:x1]
        save_png(tile, root, "play_%02d.png" % i)
    far = make_far(root)
    far.save(os.path.join(root, OUT_DIR, "far.png"))
    for s in range(3):
        save_png(pile_sprite(s), root, "pile_%d.png" % s)
    save_png(valve_sprite(), root, "valve.png")
    save_png(gate_sprite(False), root, "gate_0.png")
    save_png(gate_sprite(True), root, "gate_1.png")
    save_png(mud_sprite(), root, "mud.png")
    os.makedirs(os.path.join(root, "proofs/r42/a"), exist_ok=True)
    Image.fromarray(img, "RGBA").save(os.path.join(root, "proofs/r42/a/_eye_world.png"))
    return n


if __name__ == "__main__":
    print("run eye_build.py --paint")
