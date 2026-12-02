#!/usr/bin/env python3
"""Run 58 lane Y: build the tutorial place's shipped pictures from the kept PixelLab batches (proofs/r58/y/raw*) + the drawn kit
(tools/r58y/kit_draw.py), and write art/arenas/tutorial58/place.json (what R58TutorialArt reads).

    python tools/r58y/place_build.py

Every picture: palette-snapped to art/palette.json (backgrounds and kit to `extended`; the RedBag to the danger ramp; the GoldPost's lamp
to the parry gold ONLY in its tell drawing), alpha 0 or 255, 1 image px = 1 game px (no scaling: the trainers were redrawn at T's sizes
on small canvases). Swings are pre-rotated offline (RotSprite, tools/boss_art/rotsprite.py): never a Godot rotation.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r56b"))
sys.path.insert(0, str(ROOT / "tools/boss_art"))
import tone  # noqa: E402
from rotsprite import rotsprite  # noqa: E402

RAW = ROOT / "proofs/r58/y"
ART = ROOT / "art/arenas/tutorial58"
KIT = ROOT / "assets/world/tutorial58"


def hx(h: str) -> np.ndarray:
    return np.array([int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)], dtype=float)


PAL_BG = tone.palette("bg")
DANGER = np.array([hx(c) for c in "#4e1030 #9a1d3c #e0314a #ff7a66 #0b0912 #1a1526 #3b221f".split()])
STRAW = np.array([hx(c) for c in "#0b0912 #1a1526 #1d1b29 #3b221f #6b4230 #9c6a42 #5f5465 #75646f #8d7578 #a58983 #bd9d8a #d4b496 #e6cdaa".split()])
GOLD = np.array([hx(c) for c in "#8a4410 #e08a14 #ffc934 #fff08a".split()])


def snap(im: Image.Image, pal: np.ndarray = PAL_BG, lum_lo: float = 0.0, lum_hi: float = 1.0) -> Image.Image:
    """Nearest palette colour (RGB distance) among the palette colours whose luminance is in [lum_lo, lum_hi]; alpha 0/255."""
    a = np.array(im.convert("RGBA"))
    L = tone.lum(pal)
    p = pal[(L >= lum_lo - 1e-6) & (L <= lum_hi + 1e-6)]
    rgb = a[..., :3].reshape(-1, 3).astype(float)
    out = np.empty_like(rgb)
    for i in range(0, len(rgb), 20000):
        out[i:i + 20000] = tone.snap(rgb[i:i + 20000], p)
    a[..., :3] = out.reshape(a.shape[:2] + (3,)).astype(np.uint8)
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    a[a[..., 3] == 0] = 0
    return Image.fromarray(a)


def squeeze(im: Image.Image, lo: float, hi: float, chroma: float = 1.0) -> Image.Image:
    """Map the picture's luminance linearly into [lo, hi] (keeps its hue; chroma scaled) before the snap: a calm band."""
    a = np.array(im.convert("RGBA")).astype(float)
    rgb = a[..., :3] / 255.0
    L = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]
    op = a[..., 3] > 127
    if not op.any():
        return im
    l0, l1 = np.percentile(L[op], 1), np.percentile(L[op], 99)
    Ln = np.clip((L - l0) / max(1e-6, l1 - l0), 0, 1) * (hi - lo) + lo
    grey = L[..., None]
    col = grey + (rgb - grey) * chroma
    scale = np.where(L > 1e-4, Ln / np.maximum(L, 1e-4), 0)[..., None]
    rgb2 = np.clip(col * scale, 0, 1)
    a[..., :3] = rgb2 * 255
    return Image.fromarray(a.astype(np.uint8))


def lift(im: Image.Image, lo: float, hi: float) -> Image.Image:
    """Rank-equalise the opaque pixels' luminance into [lo, hi] (the median lands mid-range): a darker piece made as light as the others."""
    a = np.array(im.convert("RGBA")).astype(float)
    rgb = a[..., :3] / 255.0
    L = 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]
    op = a[..., 3] > 127
    v = L[op]
    order = v.argsort(kind="stable")
    rank = np.empty_like(order, dtype=float)
    rank[order] = np.linspace(0.0, 1.0, len(v))
    Ln = L.copy()
    Ln[op] = lo + (hi - lo) * rank
    scale = np.where(L > 1e-4, Ln / np.maximum(L, 1e-4), 0)[..., None]
    a[..., :3] = np.clip(rgb * scale, 0, 1) * 255
    return Image.fromarray(a.astype(np.uint8))


def crop_bbox(im: Image.Image) -> Image.Image:
    bb = im.getbbox()
    return im.crop(bb) if bb else im


def strip(frames: list[Image.Image]) -> Image.Image:
    """Frames of one size side by side (one texture; the art picks a frame by region)."""
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.alpha_composite(f, (i * w, 0))
    return out


def hang(bag: Image.Image, rope: int, deg_list: list[float], rope_col: tuple[int, int, int, int]) -> list[Image.Image]:
    """A bag on a rope: the pivot at the centre of a square canvas, the rope straight down `rope` px to the bag's top, rotated by RotSprite
    (clockwise on screen = the bag swinging to the LEFT for a positive angle in Godot's convention is handled by the caller's sign)."""
    bw, bh = bag.size
    R = rope + bh + 2
    S = 2 * R + 1
    out = []
    base = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    cx = R
    for y in range(R, R + rope):
        base.putpixel((cx, y), rope_col)
    base.alpha_composite(bag, (cx - bw // 2, R + rope))
    for d in deg_list:
        out.append(base if abs(d) < 0.01 else rotsprite(base, d))
    return out


def main() -> int:
    ART.mkdir(parents=True, exist_ok=True)
    KIT.mkdir(parents=True, exist_ok=True)
    # ------------------------------------------------ bands
    far = snap(Image.open(RAW / "raw07/far_full.png"))
    far.save(ART / "far.png")
    midsrc = RAW / "raw08/mid_full2.png"
    mid = Image.open(midsrc if midsrc.exists() else RAW / "raw07/mid_full.png").convert("RGBA")
    mid = snap(squeeze(mid, 0.06, 0.34, 0.85))
    mid.save(ART / "mid.png")
    # ------------------------------------------------ the back wall pieces (pale limestone, one calm ramp: lum 0.20-0.50)
    walls = {}
    for name, src in (("wall_a", "raw05/wall_0.png"), ("wall_b", "raw07/wall2_0.png"), ("wall_c", "raw07/wall3_0.png"),
                      ("wall_d", "raw10/walld_0.png"), ("wall_e", "raw10/walle_0.png"), ("wall_f", "raw17/wallf_0.png")):
        if not (RAW / src).exists():
            continue
        im = crop_bbox(Image.open(RAW / src).convert("RGBA"))
        im = squeeze(im, 0.24, 0.52, 0.7)  # the lead 10:36: no near-black behind the walk line
        if name == "wall_b":
            im = lift(im, 0.30, 0.55)  # its brick and passage were near-black (the lead 10:50): a gamma lift, the median to ~0.42
        im = snap(im)
        im.save(KIT / f"{name}.png")
        walls[name] = im.size
    bal = RAW / "raw08/bal_0.png"
    if bal.exists():
        im = crop_bbox(Image.open(bal).convert("RGBA"))
        snap(squeeze(im, 0.14, 0.50, 0.7)).save(KIT / "balustrade.png")
    # ------------------------------------------------ kit from sheet 2: the plank, a bracket, a corbel
    k2 = Image.open(RAW / "raw03/kit2_0.png").convert("RGBA")
    plank = k2.crop((72, 32, 164, 52))  # the plank's middle (its rim-lit left end cut: no pink stripe repeating along a layer)
    pl = np.array(snap(squeeze(plank, 0.10, 0.42, 0.9)))
    op = pl[..., 3] > 0
    for x in range(pl.shape[1]):  # a clear lit top edge (the first opaque row under the outline)
        ys = np.where(op[:, x])[0]
        if len(ys) > 2:
            pl[ys[0] + 1, x, :3] = [0xbd, 0x9d, 0x8a]
    Image.fromarray(pl).save(KIT / "plank.png")
    _trapdoor()
    snap(crop_bbox(k2.crop((40, 52, 80, 90)))).save(KIT / "bracket.png")
    snap(crop_bbox(k2.crop((215, 46, 250, 80)))).save(KIT / "corbel.png")
    # ------------------------------------------------ trainers at T's sizes (picked by eye from batch 07)
    r7 = RAW / "raw07"
    target = snap(squeeze(crop_bbox(Image.open(RAW / "raw16/tgt_0.png").convert("RGBA")), 0.06, 0.70, 0.5), STRAW)  # a ringed straw TARGET on a stand (the readers 13:30: the old one read as a lantern); tan, never gold
    target.save(KIT / "target.png")
    # down: tipped over to the right, lying on the floor (RotSprite 80 deg about its foot: the canvas padded so the foot is the centre)
    tw, th = target.size
    pad = Image.new("RGBA", (2 * th + 2, 2 * th + 2), (0, 0, 0, 0))
    pad.alpha_composite(target, (th + 1 - tw // 2, 1))
    down = crop_bbox(rotsprite(pad, 80.0))
    down.save(KIT / "target_down.png")
    snap(crop_bbox(Image.open(r7 / "post_8.png").convert("RGBA"))).save(KIT / "post.png")
    iron = snap(crop_bbox(Image.open(r7 / "iron_0.png").convert("RGBA")))
    iron.save(KIT / "iron_3.png")
    _iron_states(iron)
    gold = snap(squeeze(crop_bbox(Image.open(r7 / "gold_0.png").convert("RGBA")), 0.06, 0.46, 0.9))  # a timber post (it read near-black: a lamp post)
    gold.save(KIT / "gold_idle.png")
    _gold_tell(gold).save(KIT / "gold_tell.png")
    _gold_arm()
    # the sack: burlap, never red (it must not read as the RedBag): recoloured by luminance onto the straw/burlap ramp
    sack = crop_bbox(Image.open(r7 / "sack_9.png").convert("RGBA"))
    sack = snap(squeeze(sack, 0.10, 0.55, 0.0), np.array([hx(c) for c in "#1d1b29 #292636 #4b4357 #5f5465 #75646f #8d7578 #a58983 #bd9d8a #d4b496".split()]))
    sack.save(KIT / "sack.png")
    red = snap(crop_bbox(Image.open(r7 / "redbag_2.png").convert("RGBA")), DANGER)
    red.save(KIT / "redbag.png")
    degs = [float(d) for d in range(-90, 91, 6)]  # 31 drawings, -90..90
    rope_col = (0x8d, 0x75, 0x78, 255)
    for name, bag, rope in (("sack", sack, 40), ("redbag", red, 70)):
        strip(hang(bag, rope, degs, rope_col)).save(KIT / f"{name}_angles.png")  # T's angle = a Godot rotation (clockwise): the same sign
    # the board (a plate): widened by repeating its middle columns and rows (its planks run across: a clean stretch, no scaling)
    _board()
    _gate_arch()
    touch = _touch_props()
    hol = RAW / "raw10/hollow_1.png"
    if hol.exists():  # T's Hollow: a standing sparring figure of old armour and sacking (no face, no weapon); it rocks 1 px when struck
        hv = snap(crop_bbox(Image.open(hol).convert("RGBA")))
        hv.save(KIT / "hollow.png")
        touch["hollow"] = {"frames": {"idle": "hollow.png"}, "anchor": [hv.width // 2, hv.height]}
    # ------------------------------------------------ place.json
    place = {
        "_what": "Run 58 lane Y: the tutorial place (Father's old drill terraces in the home valley), read by game/world/r58/tutorial_art/r58_tutorial_art.gd. Written by tools/r58y/place_build.py.",
        "bands": [
            {"name": "far", "png": "res://art/arenas/tutorial58/far.png", "rate": round((far.width - 640) / 8960.0, 5), "fit": True, "x": 0, "y": 0, "z": -40},
            {"name": "mid", "png": "res://art/arenas/tutorial58/mid.png", "rate": round(max(0.0, (mid.width - 640)) / 8960.0, 5), "fit": True, "x": 0, "y": 100, "z": -30},
        ],
        "pave": [f"pave_{i}.png" for i in range(6)],
        "face": [f"face_{i}.png" for i in range(4)],
        "plank": "plank.png", "bracket": "", "post": "scaffold_post.png", "corbel": "corbel.png",
        "gate": "portcullis.png", "lamp_dark": "lamp_dark.png", "lamp_lit": "lamp_lit.png", "lamp_next": "lamp_next.png",
        "arch": "arch.png", "pier": "pier.png", "arch_geo": ARCH_GEO,
        "board": "board.png", "board_face": BOARD_FACE,
        "picto_cap": {"walk": "move", "jump": "jump", "high_jump": "hold_jump", "drop": "drop", "attack": "attack", "combo": "combo",
                      "air_attack": "r56_air_attack", "dash": "dash", "parry": "parry", "special": "r58_special", "mana": "r58_mana"},
        "trainers": {**_trainer_specs(target, down, sack, red, rope_sack=40, rope_red=70, n_angles=len(degs)), **touch},
        "rooms_by_id": _rooms(walls),
        "fg": [],
    }
    (ART / "place.json").write_text(json.dumps(place, indent=1))
    print("place_build: far", far.size, "mid", mid.size, "walls", walls)
    return 0


BOARD_FACE = [8, 8, 72, 40]
ARCH_GEO = {}


def _gate_arch() -> None:
    """The gate (the lead 10:36): a PORTCULLIS IN A STONE ARCH standing on the walk line, the opening centred on T's 24 px column; the
    arch (kept from the style frame's kit A) with its opening cut clear, the bars apart (they RISE into the arch when the gate opens),
    and a pale stone pier over the arch up to the top of the view (plain wall, not a lattice to the ceiling)."""
    global ARCH_GEO
    src = Image.open(RAW / "raw01/cutA/obj_0.png").convert("RGBA")
    a = np.array(snap(src))
    h, w = a.shape[:2]
    # the opening: x 26..77, a half circle on top centred (51.5, 30) r 26 (measured on the 4x look)
    ox0, ox1, oy, rr = 26, 78, 30, 26.5
    cx = (ox0 + ox1 - 1) / 2.0
    inside = np.zeros((h, w), bool)
    for y in range(h):
        for x in range(w):
            if ox0 <= x < ox1 and (y >= oy or (x - cx) ** 2 + (y - oy) ** 2 <= rr ** 2):
                inside[y, x] = True
    arch = a.copy()
    arch[inside] = 0
    Image.fromarray(arch).save(KIT / "arch.png")
    # the portcullis: the bars as drawn inside the opening, extended upward by repeating its top rows (it rises behind the arch)
    bars = a.copy()
    bars[~inside] = 0
    bars = bars[int(oy - rr):, ox0:ox1]
    Image.fromarray(bars).save(KIT / "portcullis.png")
    # the pier over the arch: the wall_a plain section's middle rows tiled up (pale limestone), 1 px dark outline on its sides
    wa = np.array(Image.open(KIT / "wall_a.png"))
    band = wa[30:94, 8:8 + w] if wa.shape[1] >= 8 + w else wa[30:94, :w]
    rows = []
    while sum(x.shape[0] for x in rows) < 340:
        rows.append(band)
    pier = np.concatenate(rows, axis=0)[:340].copy()
    pier = np.array(snap(squeeze(Image.fromarray(pier), 0.20, 0.40, 0.6)))  # a solid mid pier: it frames the bay, never glares, and never dark behind his start
    pier[:, 0] = [0x0b, 0x09, 0x12, 255]
    pier[:, -1] = [0x0b, 0x09, 0x12, 255]
    Image.fromarray(pier).save(KIT / "pier.png")
    ARCH_GEO = {"w": w, "h": h, "open_x": ox0, "open_w": ox1 - ox0, "open_top": int(oy - rr), "jamb_x": 2, "jamb_w": ox0 - 2}


def _trapdoor() -> None:
    """The drop lesson's patch on a plank layer (T's 48 px): a trapdoor panel with a pale frame and two hinges; lit = an amber glow
    through its boards' gaps when it is the next one; done = shut and dull."""
    from PIL import ImageDraw
    for name, fill, gap in (("idle", (0x5f, 0x54, 0x65), (0x29, 0x26, 0x36)), ("lit", (0x8d, 0x75, 0x78), (0xdc, 0x9a, 0x64)),
                            ("done", (0x4b, 0x43, 0x57), (0x1d, 0x1b, 0x29))):
        im = Image.new("RGBA", (48, 10), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.rectangle((0, 0, 47, 9), fill=(0x0b, 0x09, 0x12, 255))
        d.rectangle((1, 1, 46, 8), fill=(0xd4, 0xb4, 0x96, 255) if name != "done" else (0x75, 0x64, 0x6f, 255))  # the pale frame
        d.rectangle((3, 2, 44, 7), fill=fill + (255,))
        for x in (13, 24, 35):
            d.line((x, 2, x, 7), fill=gap + (255,))
        for x in (5, 40):  # hinges
            d.rectangle((x, 3, x + 2, 6), fill=(0x2e, 0x27, 0x42, 255))
            im.putpixel((x, 3), (0x76, 0x6c, 0x98, 255))
        im.save(KIT / f"trap_{name}.png")


def _touch_props() -> dict:
    """The TOUCH lesson's things (T 11:46: kinds lever, crank, bell; lit / done like the marks): idle as drawn, lit = a warm amber glint on
    the grip (the next one to use: never gold), done = the lever thrown (mirrored), the crank and the bell dulled one step."""
    r9 = RAW / "raw09"
    specs = {}
    for kind, pick in (("lever", 0), ("crank", 2), ("bell", 1)):
        im = snap(crop_bbox(Image.open(r9 / f"{kind}_{pick}.png").convert("RGBA")))
        a = np.array(im)
        h, w = a.shape[:2]
        op = a[..., 3] > 0
        # idle = DIM (T 13:40: of the three, only the LIT one may look lit); lit = as drawn + the amber glint (+ the art's chevron)
        snap(squeeze(im, 0.03, 0.26, 0.5)).save(KIT / f"{kind}_idle.png")
        lit = a.copy()
        L = tone.lum(a[..., :3].astype(float))
        # the grip: the topmost opaque pixels for the lever, the right-most for the crank, the lowest for the bell rope's handle
        if kind == "lever":
            ys, xs = np.where(op)
            sel = ys <= ys.min() + 4
        elif kind == "crank":
            ys, xs = np.where(op)
            sel = xs >= xs.max() - 4
        else:
            ys, xs = np.where(op)
            sel = ys >= ys.max() - 5
        for y, x in zip(ys[sel], xs[sel]):
            if L[y, x] > 0.05:
                lit[y, x, :3] = [0xdc, 0x9a, 0x64] if (x + y) % 2 else [0xf0, 0xcf, 0x8c]
        Image.fromarray(lit).save(KIT / f"{kind}_lit.png")
        if kind == "lever":
            done = Image.fromarray(a).transpose(Image.FLIP_LEFT_RIGHT)  # thrown: the handle leans the other way
        else:
            done = snap(squeeze(Image.fromarray(a), 0.04, 0.30, 0.6))
        done.save(KIT / f"{kind}_done.png")
        if kind == "bell":
            ys, xs = np.where(op)
            foot = [int(xs[ys == ys.max()].mean()), h]  # the rope's handle, where he pulls
        else:
            foot = [w // 2, h]
        specs[kind] = {"frames": {"idle": f"{kind}_idle.png", "lit": f"{kind}_lit.png", "done": f"{kind}_done.png"}, "anchor": foot}
    return specs


def _board() -> None:
    global BOARD_FACE
    b = crop_bbox(Image.open(RAW / "raw07/board_0.png").convert("RGBA"))
    a = np.array(b)
    w, h = b.size
    # widen: repeat a middle column band until the face is >= 76 px wide; heighten: repeat a middle plank row band to a 40 px face
    cx = w // 2
    add_w = max(0, 88 - w)
    band = a[:, cx - 6:cx + 6]
    parts = [a[:, :cx]]
    k = 0
    while k < add_w:
        parts.append(band[:, : min(12, add_w - k)])
        k += 12
    parts.append(a[:, cx:])
    a = np.concatenate(parts, axis=1)
    # the board's face rows: find the frame's inner rows by the posts' start (the board is the top ~60 %)
    cy = int(h * 0.30)
    add_h = 10
    a = np.concatenate([a[:cy], a[cy - 5:cy + 5][:add_h], a[cy:]], axis=0)
    out = snap(Image.fromarray(a))
    out.save(KIT / "board.png")
    W, H = out.size
    BOARD_FACE = [6, 5, W - 12, int(H * 0.55)]


def _iron_states(iron: Image.Image) -> None:
    """The IronPost with 2, 1, 0 bands left: each broken band's rows become the wood beside it, with a torn iron stub on the right."""
    a = np.array(iron)
    L = tone.lum(a[..., :3].astype(float))
    op = a[..., 3] > 0
    h, w = L.shape
    # iron rows: rows whose middle is mostly the cool dark iron (low chroma) -> found as rows where mean saturation is lowest
    rgb = a[..., :3].astype(float)
    sat = rgb.max(-1) - rgb.min(-1)
    rows = []
    for y in range(h):
        m = op[y]
        if m.sum() < 6:
            rows.append(False)
            continue
        rows.append(float(sat[y][m].mean()) < 22.0)
    bands = []
    y = 0
    while y < h:
        if rows[y]:
            y0 = y
            while y < h and rows[y]:
                y += 1
            if y - y0 >= 2:
                bands.append((y0, y))
        y += 1
    bands = bands[:3]
    for left in (2, 1, 0):
        b = a.copy()
        for (y0, y1) in bands[left:]:
            src = max(0, y0 - (y1 - y0) - 1)
            for yy in range(y0, y1):
                sy = min(h - 1, src + (yy - y0))
                row = a[sy].copy()
                row[~op[yy]] = 0
                b[yy] = np.where(op[yy][:, None], row, 0)
            # a torn stub of iron on the lit side
            if y1 - y0 >= 2:
                xs = np.where(op[y0])[0]
                if len(xs):
                    b[y0:y1, xs[-1]] = [0x2e, 0x27, 0x42, 255]
        Image.fromarray(b).save(KIT / f"iron_{left}.png")
    (KIT / "iron_bands.json").write_text(json.dumps({"bands": bands}))


def _gold_tell(gold: Image.Image) -> Image.Image:
    """The tell: the lamp cage on the post's top glows parry-GOLD (the only gold in the place). The cage = the top 14 rows' dark interior."""
    a = np.array(gold).copy()
    h, w = a.shape[:2]
    L = tone.lum(a[..., :3].astype(float))
    for y in range(0, min(14, h)):
        for x in range(w):
            if a[y, x, 3] and L[y, x] < 0.09 and 2 < x < w - 3 and 2 < y < 13:
                a[y, x, :3] = [0xff, 0xc9, 0x34] if (x + y) % 3 else [0xff, 0xf0, 0x8a]
    return Image.fromarray(a)


def _gold_arm() -> None:
    """The GoldPost's padded STRIKING arm (48 px; the readers 13:30: the post 'reads as a lamp post'): a thick timber spar (7 px) with iron
    straps and a big leather pad at its end (16 x 14), pre-rotated about its root: arm_angle 0 = level pointing left at him."""
    from PIL import ImageDraw
    arm = Image.new("RGBA", (97, 97), (0, 0, 0, 0))
    d = ImageDraw.Draw(arm)
    cx = 48
    d.rectangle((cx - 48, cx - 4, cx, cx + 3), fill=(0x0b, 0x09, 0x12, 255))
    d.rectangle((cx - 47, cx - 3, cx - 1, cx + 2), fill=(0x6b, 0x42, 0x30, 255))
    d.line((cx - 47, cx - 3, cx - 1, cx - 3), fill=(0x9c, 0x6a, 0x42, 255))
    d.line((cx - 47, cx + 2, cx - 1, cx + 2), fill=(0x3b, 0x22, 0x1f, 255))
    for x in (cx - 12, cx - 26):
        d.rectangle((x, cx - 4, x + 2, cx + 3), fill=(0x2e, 0x27, 0x42, 255))
        arm.putpixel((x + 1, cx - 3), (0x76, 0x6c, 0x98, 255))
    d.rectangle((cx - 48, cx - 8, cx - 33, cx + 6), fill=(0x0b, 0x09, 0x12, 255))
    d.rectangle((cx - 47, cx - 7, cx - 34, cx + 5), fill=(0x6b, 0x42, 0x30, 255))
    d.rectangle((cx - 47, cx - 7, cx - 34, cx - 5), fill=(0x9c, 0x6a, 0x42, 255))
    d.rectangle((cx - 47, cx + 3, cx - 34, cx + 5), fill=(0x3b, 0x22, 0x1f, 255))
    for x in (cx - 44, cx - 40, cx - 37):
        d.line((x, cx - 5, x, cx + 3), fill=(0x3b, 0x22, 0x1f, 255))
    strip([arm if deg == 0 else rotsprite(arm, float(deg)) for deg in range(-90, 91, 6)]).save(KIT / "gold_arm_angles.png")


def _trainer_specs(target: Image.Image, down: Image.Image, sack: Image.Image, red: Image.Image, rope_sack: int, rope_red: int, n_angles: int) -> dict:
    def foot(im: Image.Image) -> list[int]:
        return [im.width // 2, im.height]
    post = Image.open(KIT / "post.png")
    iron = Image.open(KIT / "iron_3.png")
    gold = Image.open(KIT / "gold_idle.png")
    mark = Image.open(KIT / "mark_idle.png")
    sack_R = rope_sack + sack.height + 2
    red_R = rope_red + red.height + 2
    return {
        "target": {"frames": {"idle": "target.png", "down": "target_down.png"}, "anchor": foot(target), "anchor_down": [down.width // 2, down.height]},
        "post": {"frames": {"idle": "post.png"}, "anchor": foot(post)},
        "iron": {"frames": {f"bands{i}": f"iron_{i}.png" for i in range(4)}, "anchor": foot(iron)},
        "gold": {"frames": {"idle": "gold_idle.png", "tell": "gold_tell.png"}, "anchor": foot(gold),
                 "arm_sheet": "gold_arm_angles.png", "arm_n": n_angles, "arm_root": [0, -gold.height + 22], "arm_anchor": [48, 48]},
        "mark": {"frames": {"idle": "mark_idle.png", "lit": "mark_lit.png", "done": "mark_done.png"}, "anchor": [20, 5], "by_w": True},
        "lip": {"frames": {"idle": "mark_idle_32.png", "lit": "mark_lit_32.png", "done": "mark_done_32.png"}, "anchor": [16, 5], "by_w": True},
        "ledge": {"frames": {"idle": "mark_idle.png", "lit": "mark_lit.png", "done": "mark_done.png"}, "anchor": [20, 5], "by_w": True},
        "block": {"frames": {"idle": "mark_idle.png", "lit": "mark_lit.png", "done": "mark_done.png"}, "anchor": [20, 5], "by_w": True},
        "trapdoor": {"frames": {"idle": "trap_idle.png", "lit": "trap_lit.png", "done": "trap_done.png"}, "anchor": [24, 0]},
        # T 13:58: a LAMP hung high that his head must touch with a full held jump (origin: the lamp's bottom centre in the air): dark, lit
        # amber when it is the next one (+ the chevron), a faint ember once touched; its rope goes up out of the view
        "highmark": {"frames": {"idle": "lamp_dark.png", "lit": "lamp_lit.png", "done": "lamp_next.png"}, "anchor": [8, 17], "rope_up": True},
        "sack": {"angle_sheet": "sack_angles.png", "angle_n": n_angles, "anchor": [sack_R, sack_R], "rope_up": True, "z": -7},
        "redbag": {"angle_sheet": "redbag_angles.png", "angle_n": n_angles, "anchor": [red_R, red_R], "z": -1, "rope_up": True},
        "pit": {"frames": {"idle": "mud.png"}, "anchor": [0, -26]},
        "log": {"frames": {"idle": "log.png"}, "anchor": [20, 8]},
    }


def _landmarks() -> set:
    """Batch 18b's four free-standing landmarks (a knight statue on a plinth, a stone lantern, a banner pole, a rack of practice spears),
    toned to the walls' calm range (they are background: no collision, no outline weight of the play layer)."""
    src = RAW / "raw18/lm_0.png"
    if not src.exists():
        return set()
    sheet = Image.open(src).convert("RGBA")
    boxes = {"lm_statue": (22, 56, 74, 176), "lm_lantern": (106, 103, 142, 176), "lm_banner": (170, 40, 224, 176), "lm_spears": (239, 86, 327, 176)}
    done = set()
    for n, b in boxes.items():
        snap(squeeze(sheet.crop(b), 0.18, 0.55, 0.7)).save(KIT / f"{n}.png")
        done.add(n)
    return done


def _rooms(walls: dict) -> dict:
    """Each lesson room's back wall (pale limestone pieces standing on the room's floor: the calm light band behind him) and landmark,
    by T's room id (data/story/r58_tutorial.json). "y" is relative to the room's floor (meta `floor`): 2 = the foot under the lip."""
    W = {k: v[0] for k, v in walls.items()}
    a, c = "wall_a", "wall_c"
    d = "wall_d" if "wall_d" in W else a
    e = "wall_e" if "wall_e" in W else c
    f = "wall_f" if "wall_f" in W else a

    def pair(p: str, q: str) -> list:
        return [(p, 0), (q, W[p])]
    # wall_b (the dark ruin, its arch passage) never stands behind the walk line (the lead 12:15: the hold-jump start sat on it)
    plan = {
        "move": pair(c, a),          # the town's last house (a lit window) where the yard begins
        "jump": pair(a, d),
        "jump_across": pair(e, c),
        "hold_jump": pair(d, a),     # the climb: the hound, the shrine niche
        "drop": pair(a, c),          # the bell frame on top
        "attack": pair(c, e),        # the rack of practice swords; the roses
        "combo": pair(a, d),         # the fountain niche
        "air_attack": pair(e, a),
        "dash": pair(d, c),
        "parry": pair(c, a),         # pale wall behind the GoldPost (the gold lamp the brightest thing)
        "touch": pair(e, d),         # the coat of arms, the trough
        "exam2": pair(f, c),         # the fight exam: the horse-head sundial and the rack of training shields (its own landmark)
        "course": pair(d, f),        # the movement exam: the hound and the trough, then the shields and the pennant
        "exam": [],                  # the open terrace edge (the valley)
        "spar": [],                  # the open ring
        "weapon": pair(a, e),
        "special": pair(d, c),
        "mana": pair(c, d),
    }
    # the rooms that share a wall pair get their own small landmark in front of it (the lead 14:52; batch 18b): never two rooms alike
    lm = _landmarks()
    extra = {"combo": [("lm_statue", 500)], "parry": [("lm_banner", 150)], "special": [("lm_lantern", 540)], "dash": [("lm_spears", 440)]}
    out = {}
    for rid, pieces in plan.items():
        ps = [{"name": f"{n}_{k}", "png": f"{n}.png", "x": x, "y": 2, "z": -20} for k, (n, x) in enumerate(pieces)]
        for n2, x2 in extra.get(rid, []):
            if n2 in lm:
                ps.append({"name": n2, "png": f"{n2}.png", "x": x2, "y": 2, "z": -19})
        if not pieces and (KIT / "balustrade.png").exists():
            bw = Image.open(KIT / "balustrade.png").width
            x = 0
            k = 0
            while x < 640:
                ps.append({"name": f"bal_{k}", "png": "balustrade.png", "x": x, "y": 2, "z": -20})
                x += bw
                k += 1
        out[rid] = {"pieces": ps}
    return out


if __name__ == "__main__":
    sys.exit(main())
