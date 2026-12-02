#!/usr/bin/env python3
"""Run 59 lane Y: the tutorial's ONE kit (row WORLD > R59 TUTORIAL PASS), built into assets/world/tutorial58/r59/.

  python tools/r59y/kit59.py

Sources (kept PixelLab drawings, drawn IN CONTEXT beside the kept kit: tools/r59y/src/, batch grids in proofs/r59/y/batches/):
  b01_gallows_g11.png  the timber gallows (inpaint_image_pro_flash, seed 11): cut into PARTS so one frame fits any pivot:
                       gal_head (post top + brace + beam start), gal_arm (beam, tiles in x), gal_end (beam end + hook), gal_hook (a hook
                       alone, for a beam carrying several sacks), gal_shaft (post, tiles in y), gal_foot (band + stone footing).
                       The plank platform is the SAME beam (plank59_m tiles in x, plank59_l / _r its iron-plated ends): one timber.
  b01_thrower_t22.png  T's new parry thrower (a timber post with a sling arm).
Drawn here (palette colours only): the pressure plates (mark59_<state>[_w]), the trapdoors (trap59_<state>), the gate lamps (lamp59_lit /
_next: a cold white-cyan flame, never amber), the next-plate chevron (arrow59), the thrower's shot (shot59: 8 x 8, gold = parry, the only
gold in the yard). Every picture: palette-snapped, alpha 0 / 255, 1 image px = 1 game px.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r58y"))
from place_build import snap, PAL_BG, GOLD  # noqa: E402

SRC = ROOT / "tools/r59y/src"
KIT = ROOT / "assets/world/tutorial58"
OUT = KIT / "r59"
OUT.mkdir(parents=True, exist_ok=True)


def hx(h: str) -> tuple[int, int, int, int]:
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


def save(im: Image.Image, name: str) -> None:
    a = np.array(im.convert("RGBA"))
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    a[a[..., 3] == 0] = 0
    Image.fromarray(a).save(OUT / name)


def crop(im: Image.Image, box: tuple[int, int, int, int]) -> Image.Image:
    c = im.crop(box)
    return c


# ---------------------------------------------------------------- the gallows parts (canvas coords of b01_gallows_g11.png)
G = snap(Image.open(SRC / "b01_gallows_g11.png").convert("RGBA"), PAL_BG)
GAL = {
    "gal_head": (14, 14, 64, 58),    # post top (x 14..32) + beam start + brace + the band at 51-57
    "gal_arm": (64, 14, 88, 26),     # the beam, plain: tiles in x (24 px)
    "gal_end": (88, 14, 112, 34),    # the beam's end plate + the hook (pivot at (16, 20) inside it)
    "gal_hook": (97, 26, 110, 34),   # the hook alone (under a long beam)
    "gal_shaft": (14, 58, 33, 124),  # the post between the brace band and the foot (66 rows, one band): tiles in y
    "gal_foot": (14, 124, 42, 142),  # the lowest band + the stone footing (18 rows)
}
for n, b in GAL.items():
    save(crop(G, b), n + ".png")

# the plank platform: the beam itself (12 rows) with its iron end plates; a 1 px pale lip on top so the walk line reads on the wall
arm = crop(G, GAL["gal_arm"])
endp = crop(G, (98, 14, 112, 26))  # the end plate without the hook
LIP = hx("#b5b4d0")
INK = hx("#0b0912")


def lipped(im: Image.Image) -> Image.Image:
    """The walk line's top row is the pale lip over the WHOLE width and the row under it opaque to the outer column (N10: 0 px gaps)."""
    a = im.copy()
    px = a.load()
    w = a.size[0]
    for x in range(w):
        px[x, 0] = LIP
        if px[x, 1][3] == 0:
            px[x, 1] = INK
    return a


save(lipped(arm), "plank59_m.png")
save(lipped(endp), "plank59_r.png")
save(lipped(endp.transpose(Image.FLIP_LEFT_RIGHT)), "plank59_l.png")

# ---------------------------------------------------------------- the pressure plates: a pale stone slab set flush (w x 6)
INK = hx("#0b0912")
STONE_HI = hx("#e6cdaa")   # gate_12
STONE = hx("#bd9d8a")      # gate_10
STONE_LO = hx("#8d7578")   # gate_08
SLATE = hx("#4b4357")      # gate_05
SLATE_LO = hx("#292636")   # gate_03
CYAN = hx("#9af5dc")       # sagitta_4 (the opal family)
CYAN_LO = hx("#2ed0be")    # sagitta_3
WHITE = hx("#f8f2e0")


def plate(w: int, state: str) -> Image.Image:
    im = Image.new("RGBA", (w, 6), (0, 0, 0, 0))
    p = im.load()
    for x in range(w):
        for y in range(6):
            edge = x == 0 or x == w - 1 or y == 5
            if state == "done":
                c = SLATE_LO if edge else (SLATE if y < 2 else SLATE_LO)
                if y == 0 and not edge:
                    c = SLATE
            else:
                c = INK if edge else (STONE_HI if y == 0 else (STONE if y < 3 else STONE_LO))
            p[x, y] = c
    if state == "lit":
        for x in range(3, w - 3):
            p[x, 2] = WHITE if (x % 6) else CYAN
            p[x, 3] = CYAN
    elif state == "idle":
        for x in range(4, w - 4, 6):  # the old engraved marks: quiet
            p[x, 2] = STONE_LO
    return im


for st in ("idle", "lit", "done"):
    save(plate(40, st), f"mark59_{st}.png")
    for w in (28, 32, 48):
        save(plate(w, st), f"mark59_{st}_{w}.png")

# ---------------------------------------------------------------- trapdoors (48 x 10): today's drawing with its amber turned cyan
AMBER_TO = {}


def recolour_warm(im: Image.Image, to_hi: tuple, to_lo: tuple) -> Image.Image:
    """Every warm bright pixel (amber / gold / orange, hue 20-60 deg, sat > 0.35, value > 0.45) -> the cool pair by its value."""
    a = np.array(im.convert("RGBA")).astype(int)
    out = a.copy()
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            r, g, b, al = a[y, x]
            if al == 0:
                continue
            mx, mn = max(r, g, b), min(r, g, b)
            v = mx / 255.0
            s = 0 if mx == 0 else (mx - mn) / mx
            warm = r >= g >= b and s > 0.35 and v > 0.45
            if warm:
                out[y, x, :3] = to_hi[:3] if v > 0.8 else to_lo[:3]
    return Image.fromarray(out.astype(np.uint8))


for st in ("idle", "lit", "done"):
    t = Image.open(KIT / f"trap_{st}.png").convert("RGBA")
    save(recolour_warm(t, CYAN, CYAN_LO), f"trap59_{st}.png")

# ---------------------------------------------------------------- gate lamps: a cold white-cyan flame (lit), a dim cyan housing (next)
save(recolour_warm(Image.open(KIT / "lamp_lit.png").convert("RGBA"), WHITE, CYAN), "lamp59_lit.png")
save(recolour_warm(Image.open(KIT / "lamp_next.png").convert("RGBA"), CYAN_LO, hx("#14808a")), "lamp59_next.png")

# ---------------------------------------------------------------- the chevron over the next plate (9 x 6), opal white with an ink rim
ar = Image.new("RGBA", (9, 6), (0, 0, 0, 0))
pa = ar.load()
for y in range(5):
    for x in range(y, 9 - y):
        pa[x, y] = WHITE if (x > y and x < 8 - y and y < 4) else INK
for x in range(4, 5):
    pa[x, 5] = INK
save(ar, "arrow59.png")

# ---------------------------------------------------------------- T's thrower + its shot
T = snap(Image.open(SRC / "b01_thrower_t22.png").convert("RGBA"), PAL_BG)
bb = T.getbbox()
thr = T.crop(bb).crop((0, 0, 31, bb[3] - bb[1]))  # the right 3 columns were the target's redrawn edge (context), not the thrower
save(thr, "thrower59.png")
# its tell (T: 40 ticks, the sling glows GOLD = this shot can be parried): the cup's pixels on the gold ramp by their value
tell = thr.copy()
tp = tell.load()
for y in range(14, 27):
    for x in range(0, 9):
        r, g, b, al = tp[x, y]
        if al == 0:
            continue
        v = (r + g + b) / 3
        tp[x, y] = hx("#fff08a") if v > 120 else (hx("#ffc934") if v > 70 else hx("#8a4410"))
save(tell, "thrower59_tell.png")
print("thrower59 bbox in its 96 canvas", bb, "foot y 84")
# the shot: an 8 x 8 gilded stone (gold ramp only: gold = parry), round-cornered, ink rim
sh = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
ps = sh.load()
G1, G2, G3, G4 = (hx(c) for c in ("#8a4410", "#e08a14", "#ffc934", "#fff08a"))
for y in range(8):
    for x in range(8):
        corner = (x in (0, 7)) and (y in (0, 7))
        if corner:
            continue
        edge = x in (0, 7) or y in (0, 7) or ((x in (1, 6)) and (y in (1, 6)))
        if edge:
            ps[x, y] = G1
        else:
            ps[x, y] = G4 if (x + y) <= 4 else (G3 if (x + y) <= 7 else G2)
save(sh, "shot59.png")
# the RED shot (T: rolls along the floor on the pressure beat: jump it): the same shape on the danger ramp
red = sh.copy()
pr = red.load()
R1, R2, R3, R4 = (hx(c) for c in ("#4e1030", "#9a1d3c", "#e0314a", "#ff7a66"))
mp = {G1: R1, G2: R2, G3: R3, G4: R4}
for y in range(8):
    for x in range(8):
        if pr[x, y][3]:
            pr[x, y] = mp.get(pr[x, y], R2)
save(red, "shot59_red.png")
print("kit59 ->", OUT)

# ---------------------------------------------------------------- the opal rim's outlines (N7): a 1 px ring round every drawing that can be
# lit, as WHITE pixels on a canvas 1 px larger on every side (pixel (x, y) of the drawing = (x + 1, y + 1) of its rim); the game colours it by
# modulate (whole colours, alpha 0 / 255). r59/rim/<the drawing's file name>.
RIM = OUT / "rim"
RIM.mkdir(exist_ok=True)


def rim_of(im: Image.Image) -> Image.Image:
    a = np.array(im.convert("RGBA"))[..., 3] > 0
    h, w = a.shape
    pad = np.zeros((h + 2, w + 2), bool)
    pad[1:-1, 1:-1] = a
    grow = pad.copy()
    grow[1:, :] |= pad[:-1, :]
    grow[:-1, :] |= pad[1:, :]
    grow[:, 1:] |= pad[:, :-1]
    grow[:, :-1] |= pad[:, 1:]
    ring = grow & ~pad
    out = np.zeros((h + 2, w + 2, 4), np.uint8)
    out[ring] = (255, 255, 255, 255)
    return Image.fromarray(out)


RIM_SRC = ["target.png", "iron_0.png", "iron_1.png", "iron_2.png", "iron_3.png", "post.png", "hollow.png", "lever_lit.png", "crank_lit.png",
           "bell_lit.png", "sack_angles.png", "r59/lamp59_lit.png", "r59/trap59_lit.png", "r59/mark59_lit.png", "r59/mark59_lit_28.png",
           "r59/mark59_lit_32.png", "r59/mark59_lit_48.png", "r59/thrower59.png", "lever_idle.png", "crank_idle.png", "bell_idle.png"]
for f in RIM_SRC:
    rim_of(Image.open(KIT / f)).save(RIM / Path(f).name)
print("rims", len(RIM_SRC))

# ---------------------------------------------------------------- N9: the band right behind the walk line, calmer and lighter (the back walls)
# and the burlap sacks a clear step darker than it. The walls' luminance mapped into [0.36, 0.60] with 70 % chroma (the pink-magenta lit
# panel of wall_d joins the stone: the lead 20:37), palette-snapped; r59/wall59_<x>.png, swapped in by place.json r59.wall_swap.
sys.path.insert(0, str(ROOT / "tools/r58y"))
from place_build import squeeze  # noqa: E402
def keep_drawn(orig: Image.Image, washed: Image.Image, sat_keep: float = 0.2) -> Image.Image:
    """The wash only on the STONE (low saturation): ivy, moss, banners and every coloured thing drawn on the wall keep their own pixels
    (the lead 21:24: the wash turned the ivy into blue-lavender blotches)."""
    o = np.array(orig.convert("RGBA")).astype(int)
    w = np.array(washed.convert("RGBA")).astype(int)
    mx = o[..., :3].max(axis=2)
    mn = o[..., :3].min(axis=2)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1), 0)
    r_, g_, b_ = o[..., 0], o[..., 1], o[..., 2]
    hue = (np.degrees(np.arctan2(np.sqrt(3) * (g_ - b_), 2 * r_ - g_ - b_)) + 360.0) % 360.0
    pinkish = (hue >= 290.0) | (hue <= 20.0)  # the lit pink-magenta panels join the stone (the lead 20:37); ivy (blue-violet, green) is kept
    keep = (sat > sat_keep) & (o[..., 3] > 0) & ~pinkish
    w[keep] = o[keep]
    return Image.fromarray(w.astype(np.uint8))


for wname in ("wall_a", "wall_b", "wall_c", "wall_d", "wall_e", "wall_f"):
    w = Image.open(KIT / f"{wname}.png").convert("RGBA")
    save(keep_drawn(w, snap(squeeze(w, 0.36, 0.60, 0.7), PAL_BG)), f"wall59_{wname[-1]}.png")
# the ring's balustrade (the spar): Seren's charcoal coat and black hair read on it (the lead 20:42: "dark on a dark balustrade")
bw = Image.open(KIT / "balustrade.png").convert("RGBA")
save(keep_drawn(bw, snap(squeeze(bw, 0.36, 0.60, 0.7), PAL_BG), 0.5), "balustrade59.png")  # its violet-grey stone is the stone itself

# the plank runs' posts: the gallows' post one step lighter with a lit left edge (the lead 21:24: "near black ... as bars")
ps = np.array(Image.open(OUT / "gal_shaft.png").convert("RGBA")).astype(float)
opq = ps[..., 3] > 0
ps[..., :3] = np.where(opq[..., None], np.clip(ps[..., :3] * 1.45 + 10, 0, 255), 0)
psi = snap(Image.fromarray(ps.astype(np.uint8)), PAL_BG).copy()
pp = psi.load()
for y in range(psi.size[1]):
    xs = [x for x in range(psi.size[0]) if pp[x, y][3] > 0]
    if len(xs) > 3:
        pp[xs[1], y] = hx("#a58983")  # gate_09: the edge light, one px in from the ink outline
save(psi, "post59_shaft.png")
# the sacks: the same 31 drawings, their burlap pulled down a step (luminance x 0.62), outline kept
sk = np.array(Image.open(KIT / "sack_angles.png").convert("RGBA")).astype(float)
op = sk[..., 3] > 0
sk[..., :3] = np.where(op[..., None], sk[..., :3] * 0.62, 0)
save(snap(Image.fromarray(sk.astype(np.uint8)), PAL_BG), "sack59_angles.png")
rim_of(Image.open(OUT / "sack59_angles.png")).save(RIM / "sack59_angles.png")
print("walls + sacks")

# N9: the straw targets a clear step darker than the washed wall (the lead 21:52: "the straw targets ... still low"): straw x 0.7, rings kept
for tname in ("target", "target_down"):
    ta = np.array(Image.open(KIT / f"{tname}.png").convert("RGBA")).astype(float)
    opt = ta[..., 3] > 0
    ta[..., :3] = np.where(opt[..., None], ta[..., :3] * 0.7, 0)
    save(snap(Image.fromarray(ta.astype(np.uint8)), PAL_BG), f"{tname}59.png")
rim_of(Image.open(OUT / "target59.png")).save(RIM / "target59.png")
print("targets")

# ---------------------------------------------------------------- TOUCH: the lever and the crank redrawn IN CONTEXT with inner drawing (the lead
# 20:37: "dark lumps"): batch 02 (inpaint_image_pro_flash beside the kit's post, 3 seeds each): lever l11, crank c22. lit = the drawing + the
# opal rim; done = the lever thrown (its drawing mirrored: the handle over to the other side) / the crank a step darker. The bells (b11-b33)
# came back floating beside their post: rejected, today's bell kept.
TOUCH = {}
for obj, src in (("lever", "b02_lever_l11.png"), ("crank", "b02_crank_c22.png")):
    im = snap(Image.open(SRC / src).convert("RGBA"), PAL_BG)
    bb = im.getbbox()
    c = im.crop(bb)
    save(c, f"{obj}59_idle.png")
    save(c, f"{obj}59_lit.png")
    if obj == "lever":
        d = c.transpose(Image.FLIP_LEFT_RIGHT)
    else:
        a = np.array(c).astype(float)
        a[..., :3] = np.where((a[..., 3] > 0)[..., None], a[..., :3] * 0.7, 0)
        d = snap(Image.fromarray(a.astype(np.uint8)), PAL_BG)
    save(d, f"{obj}59_done.png")
    rim_of(c).save(RIM / f"{obj}59_lit.png")
    rim_of(c).save(RIM / f"{obj}59_idle.png")
    TOUCH[obj] = (c.size[0], c.size[1])
    print(obj, "drawn", c.size)

# the bell ON its post (batch 03 bl22: a timber post with an iron bracket arm, the bell on a ring, a pull rope; batch 02's bells floated)
bl = snap(Image.open(SRC / "b03_bell_bl22.png").convert("RGBA"), PAL_BG).crop((58, 26, 92, 80))
save(bl, "bell59_idle.png")
save(bl, "bell59_lit.png")
ba = np.array(bl).astype(float)
ba[..., :3] = np.where((ba[..., 3] > 0)[..., None], ba[..., :3] * 0.7, 0)
save(snap(Image.fromarray(ba.astype(np.uint8)), PAL_BG), "bell59_done.png")
rim_of(bl).save(RIM / "bell59_lit.png")
rim_of(bl).save(RIM / "bell59_idle.png")
print("bell", bl.size)
