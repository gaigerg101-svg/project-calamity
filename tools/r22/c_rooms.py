#!/usr/bin/env python3
"""Run 22 lane C: the Trials' rooms. Original art composed from the kit (art/kit/src: Run 18-21 pieces and this run's PixelLab TEXT-ONLY
pieces pl22_*; no mock-up, no source picture of any kind) into three layers per room, read from the SAME layout as the game
(data/trials.json), so a picture can never drift from its floor:

  art/arenas/trials/<id>/far.png    the far plate (a parallax layer, IntroBackdrop at 640+ px wide: sky, far buildings)
  art/arenas/trials/<id>/mid.png    the mid plate (alpha: the wall the fighters pass in front of, arcades, windows; its low band is the calm
                                    band behind the fighters)
  art/arenas/trials/<id>/play.png   the room's own 1 : 1 picture (room width x 360): the floor, the platforms, the doors, the props

    python tools/r22/c_rooms.py yard|gallery|loft|all      (also writes proofs/r22/c/<id>_preview.png: the three layers at the room's start)
"""
from __future__ import annotations

import json
import math
import os
import random
import sys
import zlib
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r18"))
sys.path.insert(0, str(ROOT / "tools" / "r21"))
import kit  # noqa: E402
from kit import Canvas  # noqa: E402
from b_opening_sky import pal, ramp, rim, haze, cloud, alpha01  # noqa: E402
sys.path.insert(0, str(ROOT / "tools" / "r25"))
from c_props import Manifest  # noqa: E402  (Run 25 C1: every placed piece is written to art/arenas/trials/<id>/props.json)


def c(name: str) -> tuple[int, int, int, int]:
    """Any art/palette.json name (kit.c only knows the kit's own subset)."""
    return pal(name)

SRC = ROOT / "art" / "kit" / "src"
OUT = ROOT / "art" / "arenas" / "trials"
PROOF = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r22") / "c"
LAYOUT = json.loads((ROOT / "data" / "trials.json").read_text(encoding="utf-8"))
H = 360

# the platform pieces: name -> (surface row of the picture, left x, right x of the drawing); the collision's top y is the surface row
PLAT = {
    "column": [("pl22_ycolumn_0", 8, 8, 120), ("pl22_ycolumn_1", 8, 7, 119)],
    "balcony": [("pl22_lbalc_0", 22, 9, 120), ("pl22_lbalc_1", 25, 8, 120), ("pl22_lbalc_2", 27, 8, 120), ("pl22_lbalc_3", 26, 8, 120), ("pl22_lbalc_4", 18, 8, 120)],
    "beam": [("pl22_tbeam_0", 3, 8, 122), ("pl22_tbeam_1", 0, 7, 121)],
    "slab": [("pl22_cslab_0", 3, 16, 112), ("pl22_cslab_1", 0, 16, 112), ("pl22_cslab_2", 3, 16, 112)],
    "tribune": [("pl24_chledge_0", 11, 12, 114), ("pl24_chledge_1", 10, 13, 115)],  # Run 24: the chapel's carved tribunes (102 px wide)
}


def room_of(rid: str) -> dict:
    for r in LAYOUT["rooms"]:
        if r["id"] == rid:
            return r
    raise KeyError(rid)


def sn(name: str, gain: float = 1.0, gamma: float = 1.0, flip: bool = False, keep_largest: bool = False, only: tuple | None = None, cap: float = 1.0) -> Image.Image:
    im = kit.load_piece(name, keep_largest=keep_largest)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return kit.snap(im, gain=gain, gamma=gamma, only=only, cap=cap)


def bbox_crop(im: Image.Image) -> Image.Image:
    bb = im.getchannel("A").getbbox()
    return im.crop(bb) if bb else im


# ------------------------------------------------------------------ floor strips
def strip_prepare(name: str, gain: float, gamma: float = 1.0, key_bg: bool = True, no_red: bool = False, fill_under: str = "") -> tuple[Image.Image, int]:
    """A PixelLab floor strip (128 x 48, a flat background colour above the surface): the background connected to the top edge goes clear
    (weeds and props that stand above the surface stay), the colours are snapped to the palette, and the surface row S (the row the floor's
    walkable top is on: the median first opaque row over the columns) is returned with it."""
    im = Image.open(SRC / (name + ".png")).convert("RGBA")
    a = np.asarray(im).copy()
    if key_bg:
        bg = a[0, 0, :3].astype(int)
        near = (np.abs(a[..., :3].astype(int) - bg).max(-1) <= 5).astype(np.uint8)
        n, lab = cv2.connectedComponents(near, connectivity=4)
        top = set(lab[0].tolist()) - {0}
        clear = np.isin(lab, list(top)) & (near > 0)
        if fill_under:  # the background seen through the floor's own structure (a library floor's open braces) goes dark, not clear
            under = (near > 0) & ~clear
            fc = np.array(pal(fill_under)[:3], np.uint8)
            a[under, :3] = fc
        a[clear, 3] = 0
    first = []
    for x in range(a.shape[1]):
        ys = np.nonzero(a[:, x, 3] > 0)[0]
        first.append(int(ys[0]) if len(ys) else a.shape[0])
    s = int(np.median(first))
    if no_red:  # a crimson runner would out-shout the danger marks: its red steps become the deep teal of the hollow ramp, by value
        rgb = a[..., :3].astype(int)
        redish = (rgb[..., 0] > rgb[..., 1] * 1.45) & (rgb[..., 0] > rgb[..., 2] * 1.35) & (rgb[..., 0] > 70) & (a[..., 3] > 0)
        lum = (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]) / 255.0
        ramp_t = [pal(n)[:3] for n in ("hollow_03", "hollow_04", "hollow_05", "hollow_06", "hollow_07")]
        idx = np.clip((lum * 7.0).astype(int) - 1, 0, 4)
        for y, x in zip(*np.nonzero(redish)):
            a[y, x, :3] = ramp_t[idx[y, x]]
    im2 = kit.snap(Image.fromarray(a, "RGBA"), gain=gain, gamma=gamma)
    return im2, s


def declutter(im: Image.Image, s: int, band: int = 16) -> Image.Image:
    """Run 26 (the placement pass, GG's frames: the Gallery's floor strips each carried a candle and a book pile, the same six every 128 px,
    their flames gold and their feet sunk into the runner band): every column with something standing above the surface row s (dilated 6 px)
    is repainted, rows 0 .. s + band, from the nearest clean columns of the same strip (a shift of a multiple of 8, so the boards' grain lines
    up); what stood above the surface goes clear."""
    a = np.asarray(im).copy()
    w = a.shape[1]
    tall = (a[:max(0, s - 1), :, 3] > 0).any(axis=0)
    bad = tall.copy()
    for d in (1, 2, 3, 4, 5, 6):  # (2 left a book's scraps and a quill lying beside the cut)
        bad[d:] |= tall[:-d]
        bad[:-d] |= tall[d:]
    runs: list[tuple[int, int]] = []
    x = 0
    while x < w:
        if bad[x]:
            x0 = x
            while x < w and bad[x]:
                x += 1
            runs.append((x0, x))
        else:
            x += 1
    src = a.copy()
    for x0, x1 in runs:
        rw = x1 - x0
        done = False
        for k in range(1, 12):
            for sh in (-8 * k, 8 * k):
                if 0 <= x0 + sh and x1 + sh <= w and not bad[x0 + sh:x1 + sh].any():
                    a[:s + band, x0:x1] = src[:s + band, x0 + sh:x1 + sh]
                    done = True
                    break
            if done:
                break
        if not done:
            print("  declutter: no clean source for columns", x0, x1, "width", rw)
    a[:max(0, s - 1), :, 3] = 0
    return Image.fromarray(a, "RGBA")


EMBER = [(0x7a, 0x3f, 0x48), (0xc0, 0x7a, 0x62), (0xef, 0xb8, 0x93)]  # art/palette.json ramps.ember (hue < 30: a flame, never gold)


def ember_gold(im: Image.Image, keep: list[list[int]]) -> tuple[Image.Image, int]:
    """Run 26 (tools/r26/detect.py's gold rule, the r25final Gallery: 18 hits, small candle flames painted on the balconies and the floor that
    no manifest light lists): every gold-band pixel (hue 30-60 deg, saturation >= 0.35, value >= 0.6; the detector's own test) outside the
    manifest's light items (`keep` rects: the desks' candles lane L lights) becomes the ember ramp step of its value. Gold means parry only."""
    a = np.asarray(im.convert("RGBA")).copy()
    rgb = a[..., :3].astype(np.float32) / 255.0
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = np.where(mx - mn == 0, 1e-6, mx - mn)
    r_, g_, b_ = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hue = np.where(mx == r_, ((g_ - b_) / d) % 6, np.where(mx == g_, (b_ - r_) / d + 2, (r_ - g_) / d + 4)) * 60.0
    sat = np.where(mx == 0, 0, (mx - mn) / np.where(mx == 0, 1, mx))
    m = (hue >= 30) & (hue <= 60) & (sat >= 0.35) & (mx >= 0.6) & (a[..., 3] > 0) & (mx - mn > 0)
    for x, y, w, h in keep:
        m[max(0, y):y + h, max(0, x):x + w] = False
    v = mx[m]
    idx = np.clip(((v - 0.6) / 0.4 * 3).astype(int), 0, 2)
    a[m, :3] = np.array(EMBER, np.uint8)[idx]
    return Image.fromarray(a, "RGBA"), int(m.sum())


def floor_layer(cv: Canvas, names: list[str], order: list[int], x0: int, x1: int, floor_y: int, gain: float, joint: tuple[str, str, str], gamma: float = 1.0,
                key_bg: bool = True, no_red: bool = False, fill_under: str = "", clean: bool = False) -> None:
    """The floor from x0 to x1: strips in `order`, each placed so its surface row lands on floor_y, a joint (a shadowed stone course) at each
    seam from the surface down, and the rows under the strips filled down to the bottom of the picture. `clean` (Run 26): declutter() each strip."""
    preps = [strip_prepare(n, gain, gamma, key_bg, no_red, fill_under) for n in names]
    if clean:
        preps = [(declutter(im, s_), s_) for im, s_ in preps]
    x = x0
    i = 0
    seam_x: list[int] = []
    while x < x1:
        im, s = preps[order[i % len(order)]]
        cv.paste(im, x, floor_y - s)
        x += 128
        seam_x.append(x)
        i += 1
    # the rows under the strips (a strip is 48 tall and its surface sits ~10 rows down: 38 rows of floor face): fill to the picture's bottom
    last = {}
    for y in range(floor_y, H):
        pass
    for xx in range(x0, min(x1, cv.w)):
        col = cv.get(xx, floor_y + 34)
        for y in range(floor_y + 35, H):
            if cv.get(xx, y)[3] == 0:
                k = (y - (floor_y + 34)) / max(1, (H - floor_y - 34))
                cv.put(xx, y, c(joint[2]) if k > 0.5 else col)
    # seam joints: a one-column shadow and a lit edge, broken now and then (a worn joint)
    for sx in seam_x[:-1]:
        for y in range(floor_y + 2, H):
            if (y + sx) % 7 == 0:
                continue
            cv.put(sx - 1, y, c(joint[0]))
            cv.put(sx, y, c(joint[1]))


# ------------------------------------------------------------------ platforms
def platform_art(kind: str, x: int, y: int, w: int, k: int, flip: bool = False, gain: float = 0.85) -> tuple[Image.Image, int, int]:
    """The picture of one platform and where to paste it (the surface row on y, the drawing's left edge on x)."""
    if kind == "ledge":
        return ledge(w, k), x, y
    pieces = PLAT[kind]
    name, s, x0, x1 = pieces[k % len(pieces)]
    im = sn(name, gain=gain, gamma=1.05, flip=flip)
    if flip:
        x0, x1 = 128 - x1, 128 - x0
    im = im.crop((x0, 0, x1, im.height))
    return im, x, y - s


def ledge(w: int, k: int) -> Image.Image:
    """A broken stone ledge cut from the yard's own flagstone strip (PixelLab, text-only): the lit flagstone top and the foundation courses
    under it, a torn underside with hanging stones, crumbled ends. Surface row 0."""
    im, s = strip_prepare(f"pl22_yfloor_{(k * 2 + 1) % 7}", 0.66)
    h = 24
    src = im.crop((0, s, 128, s + h)).copy()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.alpha_composite(src.crop((4 + (k * 9) % 20, 0, 4 + (k * 9) % 20 + w, h)), (0, 0))
    px = out.load()
    rng = random.Random(77 + k)
    for xx in range(w):  # the torn underside: each column loses 3..9 px from the bottom, a few stones hang lower
        cut = 3 + int(5 * (0.5 + 0.5 * math.sin(xx / 5.0 + k) * math.sin(xx / 2.7 + 1.0)))
        if rng.random() < 0.08:
            cut = 0
        for yy in range(h - cut, h):
            px[xx, yy] = (0, 0, 0, 0)
    for edge in (list(range(0, 6)), list(range(w - 6, w))):  # crumbled ends
        for xx in edge:
            depth = min(xx, w - 1 - xx)
            for yy in range(0, h):
                if rng.random() < 0.55 - depth * 0.1 and yy > 2:
                    px[xx, yy] = (0, 0, 0, 0)
    return out


# ------------------------------------------------------------------ props, doors, shrine
# Run 26 lane C: `--r26` builds the polished take of a room into <layer>_r26.png + props_r26.json (F2 WORLD > R26 ROOM POLISH plays them; OFF =
# the Run 25 files, rebuilt byte-identical without the flag). Every Run 26 change is behind `if R26:`.
R26 = False
# Run 26: the Chapel's take (its reward pedestal gone) split the blind judge (order 1 kept it, order 2 preferred Run 25): ROOM POLISH plays the
# Run 25 Chapel; the take is kept as <layer>_r26alt.png + props_r26alt.json (data trials.json chapel "polish_alt") for GG's DECIDE page.
ALT_ONLY = ("chapel",)
SUPPORT_W = 0  # the width a fallen column rests on (set by column_support / rubble_bed; written into the manifest)


def SUF() -> str:
    return "_r26" if R26 else ""


# Run 26 (lane L draws, lane C places): the Yard's own light source, a pair of braziers at the way on (L's PixelLab takes a/b/c,
# art/arenas/trials/yard/brazier_<take>.png, sprite-local light anchor = the flame centre, flame box). Both right of the shrine (the first as drawn), the second
# right of it (mirrored, so the pair faces each other before the gate). YARD_BRAZIER=a|b|c picks the take (default a), =off builds none.
BRAZIERS = {"a": ((16, 15), (5, 0, 19, 25)), "b": ((15, 12), (6, 0, 19, 31)), "c": ((15, 12), (5, 0, 21, 28))}
BRAZIER_X = (1310, 1354)
# take 2 (the lead + lane L: the "unchanged" detector, 1.7 % of the Yard changed: GG lands at the LEFT stop and saw the Run 25 Yard): a second
# facing pair at the entry, flanking the walk in from the arch (door_2 ends at 56, the wall stub ruin_1 109-192 between them, the first column's
# rubble from ~260): the walk runs from fire to fire. YARD_BRAZIER_ENTRY=0 builds the gate pair only.
BRAZIER_ENTRY_X = (76, 216)  # centres: the pair before the gate, right of the shrine: clear of the plinth (1249-1275), of the shrine's "Q GRIMOIRE"
# prompt (centred on 1262, ~1230-1294, y 258-274: lane L's still showed it over a flame at 1226) and of the door (from 1373)


def foot_row(im: Image.Image, k: float = 0.4) -> int:
    """The row a standing piece's feet are drawn on: the lowest row at least k of its widest row wide (a thin post or spike below the feet
    does not count; tools/r25/c_props_check.py uses the same rule)."""
    a = np.asarray(im.convert("RGBA"))[..., 3] > 0
    ws = a.sum(axis=1)
    rows = np.nonzero(ws >= k * ws.max())[0]
    return int(rows[-1])


def yard_braziers(man: Manifest, cv: Canvas, fy: int) -> None:
    import os
    take = os.environ.get("YARD_BRAZIER", "a").lower()
    if not R26 or take not in BRAZIERS:
        return
    src_path = f"art/arenas/trials/yard/brazier_{take}.png"
    src = Image.open(ROOT / src_path).convert("RGBA")
    (ax, ay), (fx, fy0, fw, fh) = BRAZIERS[take]
    raw = os.environ.get("YARD_BRAZIER_RAW", "0") == "1"  # take 1's placement (the PNG's last row on 319): the strict check's red case
    foot = foot_row(src)
    if not raw:  # (the judge on take 1: the drawn feet ended ~9 px over the walk line) the feet row ON the walk line, sunk one row like
        src = src.crop((0, 0, src.width, foot + 1))  # his own feet; the thin post below the feet is cut
    ids = []
    pairs = [BRAZIER_X]
    if os.environ.get("YARD_BRAZIER_ENTRY", "1") != "0":
        pairs.insert(0, BRAZIER_ENTRY_X)
    for cx, i in [(cx, i) for pr in pairs for i, cx in enumerate(pr)]:
        flip = i == 1
        im = src.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if flip else src
        w, h = im.size
        x, y = (cx - w // 2, fy - h) if raw else (cx - w // 2, fy + 1 - foot)
        cv.paste(im, x, y)
        lx = (w - 1 - ax) if flip else ax
        bx = (w - fx - fw) if flip else fx
        e = man.add(f"brazier_{take}", "brazier", "brazier", "play", [x, y, w, h], {"kind": "floor", "y": fy},
                {"kind": "brazier", "x": x + lx, "y": y + ay, "colour": "#f09868", "box": [x + bx, y + fy0, fw, fh], "px": 0}, None, "light")
        e["mirrored"] = flip
        e["src"] = src_path  # the strict check reads its feet row from the drawing
        if not raw:
            e["src_rows"] = foot + 1
        ids.append(e)
    for j in range(0, len(ids), 2):  # each a mirrored pair (the checker's repeat rule)
        ids[j]["pair"], ids[j + 1]["pair"] = ids[j + 1]["id"], ids[j]["id"]


def column_support(cv: Canvas, im: Image.Image, ox: int, oy: int, fy: int, k: int) -> int:
    """Run 25 (GG, 15:20: the fallen columns "sit on the wall band, not on the floor"): a fallen column ledge rests on two rough stone blocks
    that stand on the walk line (the blocks drawn under the column, lit top, a dark joint); returns the support's bottom row (fy + 1)."""
    bb = im.getchannel("A").getbbox() or (0, 0, im.width, im.height)
    x0, x1, bottom = ox + bb[0], ox + bb[2], oy + bb[3]
    w = x1 - x0
    for cx in (x0 + w * 22 // 100, x0 + w * 74 // 100):
        bw = 18 + (k % 2) * 4
        top = bottom - 3
        kit.ashlar(cv, cx - bw // 2, top, bw, fy + 1 - top, ["gate_03", "gate_04", "gate_05", "gate_05"], course=6, seed=31 + k * 7 + cx, base=1, quiet=True)
        cv.rect(cx - bw // 2, top, bw, 1, c("gate_07"))  # lit like the floor's stones (the wall band behind stays dark)
        cv.rect(cx - bw // 2, top, 1, fy + 1 - top, c("gate_06"))
        cv.rect(cx + bw - bw // 2 - 1, top, 1, fy + 1 - top, c("ink"))
    global SUPPORT_W
    SUPPORT_W = 2 * (18 + (k % 2) * 4)  # Run 26: what the column rests on (the strict check: >= 60 % of its width)
    return fy + 1


def _shade(im: Image.Image, k: float) -> Image.Image:
    """Darker by k (value x k), snapped back to the palette (the calm band's values for a thing behind the fighters)."""
    a = np.asarray(im.convert("RGBA")).astype(np.float32)
    a[..., :3] *= k
    return kit.snap(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA"), gain=1.0, gamma=1.0)


def rubble_bed(cv: Canvas, im: Image.Image, ox: int, oy: int, fy: int, k: int, strip: str = "pl22_yfloor_1", gain: float = 0.66) -> int:
    """Run 26 (the blind judge on v3-r25-final: the fallen columns' two support blocks "look a bit like boxes or stilts"): a fallen column lies
    on a heap of broken slabs of the room's own floor (chunks cut from its flagstone strip, the same stone it fell on): a rounded mound
    narrower than the column at its top and spreading past both ends on the floor, a few chips fallen beside it, the chunks darkened a step
    toward the bottom (the heap's own shadow); returns the heap's bottom row (fy + 1)."""
    st, s0 = strip_prepare(strip, gain)
    flag = st.crop((0, s0, 128, s0 + 14))  # the flagstone rows: the chunks
    bb = im.getchannel("A").getbbox() or (0, 0, im.width, im.height)
    x0, x1 = ox + bb[0], ox + bb[2]
    top = oy + bb[3] - 5  # tucked under the column's lower edge
    h = fy + 1 - top
    rng = random.Random(901 + k * 13)
    w = x1 - x0
    cx = x0 + w // 2

    def half_at(y: int) -> int:
        u = max(0.0, min(1.0, (y - top) / max(1, h - 1)))
        return int(w * (0.28 + 0.30 * math.sqrt(u)))

    rows: list[tuple[int, int]] = []
    y = fy + 4  # (the judge on take 1: the heap "hangs on the wall band ~20 px above the floor") its lowest chunks lie IN the floor's top band
    while y > top + 2:
        ch = rng.randint(5, 8)
        rows.append((y - ch, ch))
        y -= ch - 2  # the chunks overlap: no straight course
    for y0, ch in rows:  # bottom row first, so the upper chunks lie on the lower ones
        hw = half_at(y0 + ch // 2)
        xx = cx - hw - rng.randint(0, 4)
        while xx < cx + hw:
            cw = rng.randint(9, 16)
            sx = rng.randint(0, 128 - cw)
            sy = rng.randint(0, 14 - min(ch, 14))
            chunk = flag.crop((sx, sy, sx + cw, sy + ch)).copy()
            a = np.asarray(chunk).copy()
            for cxx in range(cw):  # round the chunk: its corners and a ragged outline go clear
                for cyy in range(ch):
                    edge = min(cxx, cw - 1 - cxx) + min(cyy, ch - 1 - cyy)
                    if edge < 1 or (edge < 2 and rng.random() < 0.5):
                        a[cyy, cxx, 3] = 0
            chunk = Image.fromarray(a, "RGBA")
            u = (y0 - top) / max(1, h)
            chunk = _shade(chunk, 0.85 + 0.15 * u)  # lit like the floor it lies on at the foot (take 1 darkened the foot into the wall band)
            cv.paste(chunk, xx, y0)
            xx += cw - rng.randint(1, 3)
    for side in (-1, 1):  # a few chips fallen on the floor past the mound's foot
        for j in range(2):
            fx = cx + side * (half_at(fy) + 4 + j * 5 + rng.randint(0, 2))
            sx = rng.randint(0, 120)
            chip = _shade(flag.crop((sx, 2, sx + 4, 5)), 0.7)
            cv.paste(chip, fx, fy - 2)
    global SUPPORT_W
    SUPPORT_W = 2 * half_at(fy)
    return fy + 1


def ledge_pier(cv: Canvas, im: Image.Image, ox: int, oy: int, fy: int, k: int, avoid: list, strip: str = "pl22_yfloor_1", gain: float = 0.66,
               dark: float = 0.82, key_bg: bool = True) -> tuple:
    """Run 26 (GG's frames: a wall ledge "reads as floating rubble"): a ledge stands on a broken pier from its underside to the floor, built of
    the room's own foundation stone (the courses under its floor strip's surface). Take 2 (the lead's eye on take 1: "flat dark boxes"): no
    straight side: course by course (5-8 rows) each edge steps in or out by 0-3 px, the pier widening toward the floor (a third of the ledge
    at the top, +10 px at the foot), each course's top row lit and its left two columns lit, the right column shadowed, value x dark (0.82,
    lighter than take 1's 0.62), a ragged top, fallen chips at its foot. The pier's x avoids every rect in `avoid`. Returns (x, w, top)."""
    st, s0 = strip_prepare(strip, gain, key_bg=key_bg)
    found = st.crop((0, s0 + 16, 128, min(st.height, s0 + 36)))
    bb = im.getchannel("A").getbbox() or (0, 0, im.width, im.height)
    lx0, lx1 = ox + bb[0], ox + bb[2]
    lw = lx1 - lx0
    top = oy + bb[1] + 8  # behind the ledge's own body (it draws over the pier's top)
    px_, pw = lx0 + lw // 2, max(14, min(24, lw // 3))
    found_spot = False
    for pw_try in range(max(14, min(24, lw // 3)), 7, -2):  # the widest pier that fits under the ledge clear of `avoid`, nearest the middle
        wb_try = pw_try + 10
        for cxx in sorted(range(lx0 + wb_try // 2, lx1 - wb_try // 2 + 1), key=lambda q: abs(q - (lx0 + lw // 2))):
            r = [cxx - wb_try // 2 - 4, top, wb_try + 8, fy + 1 - top]
            if not any(r[0] < a[0] + a[2] and a[0] < r[0] + r[2] and r[1] < a[1] + a[3] and a[1] < r[1] + r[3] for a in avoid):
                px_, pw, found_spot = cxx, pw_try, True
                break
        if found_spot:
            break
    wb = pw + 10
    rng = random.Random(611 + k * 17)
    H_ = fy + 1 - top
    W_ = wb + 8
    col = Image.new("RGBA", (W_, H_), (0, 0, 0, 0))
    y = H_
    while y > 0:
        sx = rng.randint(0, 128 - W_)
        col.alpha_composite(found.crop((sx, 0, sx + W_, found.height)), (0, y - found.height))
        y -= found.height
    a = np.asarray(_shade(col, dark)).copy()
    a[:, :, 3] = 0
    src = np.asarray(_shade(col, dark))
    lit_top = np.asarray(_shade(col, min(1.0, dark * 1.3)))
    ink = np.array(c("ink")[:3], np.uint8)
    lit = np.array(c("gate_05")[:3], np.uint8)
    lit2 = np.array(c("gate_04")[:3], np.uint8)
    y = H_
    while y > 0:
        ch = rng.randint(5, 8)
        y0 = max(0, y - ch)
        u = y0 / max(1, H_)
        w_here = int(pw + (wb - pw) * u)
        l = (W_ - w_here) // 2 + rng.randint(-2, 2)
        r_ = l + w_here + rng.randint(-2, 2)
        l, r_ = max(0, l), min(W_, r_)
        a[y0:y, l:r_] = src[y0:y, l:r_]
        a[y0:y, l:r_, 3] = 255
        a[y0, l:r_, :3] = lit_top[y0, l:r_, :3]  # the course's lit top
        a[y0:y, l, :3] = lit
        if r_ - l > 3:
            a[y0:y, l + 1, :3] = lit2
        a[y0:y, r_ - 1, :3] = ink
        a[y - 1, l:r_, :3] = np.minimum(a[y - 1, l:r_, :3], src[y - 1, l:r_, :3])  # the joint under the course
        y = y0
    for xx in range(W_):  # the ragged top: broken stones under the ledge
        a[:rng.randint(0, 5), xx, 3] = 0
    x = px_ - W_ // 2
    cv.paste(Image.fromarray(a, "RGBA"), x, top)
    for side in (-1, 1):  # chips fallen at its foot
        for j in range(2):
            fx = px_ + side * (wb // 2 + 3 + j * 4 + rng.randint(0, 2))
            sxx = rng.randint(0, 120)
            cv.paste(_shade(found.crop((sxx, 2, sxx + 3, 4)), dark), fx, fy - 1)
    return px_ - wb // 2 - 1, wb + 2, top


def rod_xs(x0: int, x1: int, by: int, behind: list, k: float, keep_off: list, stops: list) -> tuple:
    """Run 26: where a beam's two rods go so they cross no bell on the parallax plate behind (the Loft's bells hang on the mid plate: a rod at play
    x is over a bell at plate x b when x - L lies in b - k L .. b - k L + w): the left rod in the beam's left half, the right rod in its right
    half, each the spot that crosses a bell at the fewest camera positions (the GG frames' stops weigh 20), 5 px clear of every lantern line."""
    def cost(x: int) -> float:
        if any(abs(x - q) < 5 for q in keep_off):
            return 1e9
        n = 0.0
        for L in list(range(0, 481, 8)) + stops * 20:
            for bx, bw in behind:
                if bx - k * L - 1 <= x - L <= bx - k * L + bw:
                    n += 1
        return n
    mid = (x0 + x1) // 2
    left = min(range(x0 + 4, mid - 8), key=lambda x: (cost(x), abs(x - (x0 + 10))))
    right = min(range(mid + 8, x1 - 6), key=lambda x: (cost(x), abs(x - (x1 - 12))))
    return left, right


def hang_chains(cv: Canvas, im: Image.Image, ox: int, oy: int, top: int = 0, xs: tuple | None = None) -> None:
    """Run 26 (GG's frames: the loft's beams float): a beam hangs from the roof on two iron rods near its ends: a 2 px solid rod (dark, a lit
    left column), a strap where it meets the beam."""
    bb = im.getchannel("A").getbbox() or (0, 0, im.width, im.height)
    x0, x1, by = ox + bb[0], ox + bb[2], oy + bb[1]
    for x in (xs or (x0 + 10, x1 - 12)):
        cv.rect(x, top, 2, by - top + 1, c("gate_02"))
        cv.rect(x, top, 1, by - top + 1, c("gate_04"))
        cv.rect(x - 2, by - 2, 6, 3, c("gate_03"))
        cv.rect(x - 2, by - 2, 6, 1, c("gate_05"))


def beam_posts(cv: Canvas, im: Image.Image, ox: int, oy: int, fy: int, avoid: list | None = None) -> list:
    """Run 26 (the Build 1 critic, worst frame 1: the Loft's hanging rods were drawn in front of the bells and through them at every stop: the
    bells hang on the mid plate, a rod on the play plate can't pass behind them): a beam stands on two timber posts from its underside to
    the deck, the loft's own timber (dark leather, a lit left column, an ink right edge), a stone pad on the deck; nothing above the beam, so
    no support ever crosses a bell (they hang above every beam's underside). Returns the posts' rects."""
    bb = im.getchannel("A").getbbox() or (0, 0, im.width, im.height)
    x0, x1, by = ox + bb[0], ox + bb[2], oy + bb[3] - 3
    out = []
    def clear(x: int) -> bool:
        return not any(x - 3 < a[0] + a[2] and a[0] < x + 10 for a in (avoid or []))
    for x in (next((q for q in range(x0 + 10, x0 + 70) if clear(q)), x0 + 10), next((q for q in range(x1 - 15, x1 - 75, -1) if clear(q)), x1 - 15)):
        cv.rect(x, by, 7, fy + 1 - by, c("leather_dark"))
        cv.rect(x, by, 1, fy + 1 - by, c("leather_mid"))
        cv.rect(x + 1, by, 1, fy + 1 - by, c("leather_mid"))
        cv.rect(x + 6, by, 1, fy + 1 - by, c("ink"))
        for yy in range(by + 6, fy, 9):  # the grain
            cv.put(x + 3, yy, c("gate_02"))
        inward = 1 if x < (x0 + x1) // 2 else -1  # a knee brace up to the beam's underside, toward the beam's middle: a trestle, not a stilt
        for i in range(14):
            bx = x + (7 if inward > 0 else -3) + inward * i
            cv.rect(bx, by + 14 - i, 3, 2, c("leather_dark"))
            cv.put(bx, by + 14 - i, c("leather_mid"))
        cv.rect(x - 2, fy - 2, 11, 3, c("gate_03"))  # the pad on the deck
        cv.rect(x - 2, fy - 2, 11, 1, c("gate_05"))
        out.append([x - 2, by, 11, fy + 1 - by])
    return out


def man_platform(man: Manifest, im: Image.Image, ox: int, oy: int, py_: int, kind: str, bottom: int = -1) -> None:
    """Run 25 C1: a ledge's drawing in the manifest (structure: its rect is what a prop must not meet; it stands on its own collision)."""
    bb = im.getchannel("A").getbbox() or (0, 0, im.width, im.height)
    h = (bottom - (oy + bb[1])) if bottom > 0 else (bb[3] - bb[1])  # a supported column reaches the floor
    e = man.structure(f"ledge:{kind}", "platform", "play", [ox + bb[0], oy + bb[1], bb[2] - bb[0], h], {"kind": "floor", "y": bottom - 1} if bottom > 0 else {"kind": "wall", "y": py_})
    if kind == "column" and bottom > 0 and R26:
        e["support_w"] = SUPPORT_W


def man_door(man: Manifest, cv: Canvas, im: Image.Image, piece: str, cx: int, fy: int, way_on: bool) -> None:
    """Run 25 C1: a door stands on the floor (place_foot), written down; the way on carries the anchor of its warm spill (lane L)."""
    e = man.stand(cv, im, piece, cx, fy, "floor", "door", sink=0, cls="structure")
    if way_on:
        x, y, w, h = e["rect"]
        e["light"] = {"kind": "door", "x": cx, "y": fy - h // 3, "at": [cx, fy - h // 3], "colour": "#e8b070", "box": [x + w // 4, y + h // 4, w // 2, h * 3 // 4], "px": 0}


def man_shrine(man: Manifest, cx: int, fy: int) -> None:
    """Run 25 C1: the shrine's plinth (drawn by plinth()) and the anchor of the live flame the room draws over its bowl."""
    man.structure("plinth", "shrine", "play", [cx - 13, fy - 29, 26, 29], {"kind": "floor", "y": fy},
                  {"kind": "shrine", "x": cx, "y": fy - 36, "colour": "#ff9a3c", "box": [cx - 4, fy - 44, 8, 14], "px": 0})


REWARD_ALTAR_H = 16  # lane A floats the reward's icon ~20 px over its top (Chain.add_reward_altar gets the foot point)


def reward_altar(man: Manifest, cv: Canvas, r: dict, fy: int) -> None:
    """Run 25 C3: the room's reward altar at data "reward_x": a small stone pedestal (20 x 16, one sunk row), cool stone and steel (gold means
    parry only), a shallow dish on top where lane A's item floats; in the manifest with the anchor of the light lane L gives it (kind "reward",
    where the item floats)."""
    if "reward_x" not in r:
        return
    cx = int(r["reward_x"])
    if R26:  # Run 26 (the blind judge: "a small grey block sits loose near the candle stand"; one reward now, so the grammar of six altars is
        # gone): no pedestal; the item floats before the altar's steps (lane A's node) and nothing is left standing once it is taken. The
        # manifest keeps the spot (a footprint on the floor) and the anchor lane L lights the floating item from.
        man.add("code:reward_spot", "reward_altar", "reward_altar", "play", [cx - 4, fy - 1, 8, 1], {"kind": "floor", "y": fy},
                {"kind": "reward", "x": cx, "y": fy - REWARD_ALTAR_H - 20, "colour": "#b5b4d0", "box": [cx - 4, fy - 16, 8, 2], "px": 0}, None, "structure")
        return
    def rr(x0: int, y0: int, w: int, h: int, col: str) -> None:
        cv.rect(cx + x0, fy + y0, w, h, c(col))
    rr(-10, -3, 20, 4, "gate_03")  # the plinth step (one row sunk into the floor)
    rr(-10, -3, 20, 1, "gate_05")
    rr(-7, -12, 14, 9, "gate_04")  # the shaft: lit left, dark right, a carved line
    rr(-7, -12, 1, 9, "gate_05")
    rr(6, -12, 1, 9, "gate_02")
    rr(-3, -9, 6, 1, "dream_05")
    rr(-2, -7, 4, 1, "gate_02")
    rr(-9, -15, 18, 3, "gate_05")  # the top slab and its dish
    rr(-9, -15, 18, 1, "gate_06")
    rr(-4, -15, 8, 1, "ink")
    rr(-9, -13, 18, 1, "gate_03")
    man.add("code:reward_altar", "reward_altar", "reward_altar", "play", [cx - 10, fy - 15, 20, 16], {"kind": "floor", "y": fy},
            {"kind": "reward", "x": cx, "y": fy - REWARD_ALTAR_H - 20, "colour": "#b5b4d0", "box": [cx - 4, fy - 16, 8, 2], "px": 0}, None, "prop")


def place_foot(cv: Canvas, im: Image.Image, cx: int, floor_y: int, sink: int = 0) -> None:
    """Paste a prop standing on the floor line: bottom edge on floor_y (+sink), centred on cx."""
    bb = im.getchannel("A").getbbox()
    im = im.crop(bb)
    cv.paste(im, cx - im.width // 2, floor_y - im.height + sink)


def plinth(cv: Canvas, cx: int, floor_y: int) -> None:
    """The shrine's altar (the flame is drawn live by the room): a stepped stone plinth and an iron bowl, 30 px tall."""
    def r(x0: int, y0: int, w: int, h: int, col: str) -> None:
        cv.rect(cx + x0, floor_y + y0, w, h, c(col))
    r(-13, -6, 26, 6, "gate_03")
    r(-13, -6, 26, 1, "gate_05")
    r(-9, -22, 18, 16, "gate_04")
    r(-9, -22, 1, 16, "gate_06")
    r(8, -22, 1, 16, "gate_02")
    for yy in (-16, -10):
        r(-9, yy, 18, 1, "gate_03")
    r(-12, -25, 24, 3, "gate_05")
    r(-12, -25, 24, 1, "gate_06")
    r(-9, -28, 18, 3, "gate_03")  # the bowl
    r(-9, -28, 18, 1, "gate_05")
    r(-7, -29, 14, 1, "ink")
    for i in range(4):  # embers lying in the bowl (the live flame sits above them)
        cv.put(cx - 4 + i * 3, floor_y - 28, c("belltower_06"))


def door_piece(name: str, gain: float, flip: bool = False) -> Image.Image:
    """A door of the kit with its flat backing cleared (the piece comes on a dark slab): only the arch and its leaves stay."""
    im = Image.open(SRC / (name + ".png")).convert("RGBA")
    im = kit.load_piece_img(kit.key_flat(im, 18))
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return kit.snap(im, gain=gain, gamma=1.05)


def door_exit(cv: Canvas, cx: int, floor_y: int, name: str, gain: float, flip: bool = False) -> None:
    place_foot(cv, door_piece(name, gain, flip), cx, floor_y)


# ------------------------------------------------------------------ the sky and the far plates
def sky_gradient(cv: Canvas, names: list[str], y0: int, y1: int, power: float = 1.0) -> None:
    for y in range(y0, y1):
        v = ((y - y0) / max(1, y1 - y0)) ** power
        for x in range(cv.w):
            cv.put(x, y, ramp(names, v, x, y))


def glow(cv: Canvas, names: list[str], cx: int, cy: int, rx: int, ry: int, base_y1: int, power: float = 1.15, k: float = 0.5, y0: int = 0) -> None:
    """The sky gradient with a radial warm glow added (a hidden sun / a lit horizon): value = vertical ramp + k * (1 - d)^2 inside the ellipse."""
    for y in range(y0, base_y1):
        for x in range(cv.w):
            v = ((y - y0) / max(1, base_y1 - y0)) ** power
            d = math.hypot((x - cx) / rx, (y - cy) / ry)
            v += k * max(0.0, 1.0 - d) ** 2
            cv.put(x, y, ramp(names, v, x, y))


def stars(cv: Canvas, n: int, y1: int, seed: int, col: str = "dream_08") -> None:
    rng = random.Random(seed)
    for _ in range(n):
        x, y = rng.randrange(cv.w), rng.randrange(8, y1)
        cv.put(x, y, c(col))
        if rng.random() < 0.15:
            cv.put(x + 1, y, c("dream_05"))


def clouds(cv: Canvas, rows: list[tuple], light_cols: list[str]) -> None:
    for name, x, y, g, s, fl in rows:
        cl = rim(cloud(name, g, s, fl), (0, 1), light_cols, depth=1, strength=1.0)
        cv.paste(cl, x, y)


def hazed(name: str, k: float, to: str, gain: float = 0.9, flip: bool = False, crop: tuple | None = None, only: tuple | None = None) -> Image.Image:
    im = kit.load_piece(name)
    if crop:
        im = im.crop(crop)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    return kit.snap(haze(im, k, to), gain=gain, only=only)


def tower_lights(im: Image.Image) -> Image.Image:
    """The far tower is a calm silhouette (hazed to the sky); it gets a faint life back: the lit window panes of the kit piece stay as dim warm
    specks (the piece's own warm pixels, darkened and capped), and a one-pixel cool rim along the edges that face the glow (the left and the roofline),
    a step above the body. Alpha stays 0 / 255."""
    a = np.asarray(im.convert("RGBA")).copy()
    h, w = a.shape[:2]
    op = a[..., 3] > 0
    body = a[..., :3].astype(int)
    warm = op & (body[..., 0] > body[..., 2] + 6) & (body[..., 0] > 70)
    rim = np.zeros_like(op)
    left = np.zeros_like(op)
    left[:, 1:] = op[:, 1:] & ~op[:, :-1]
    up = np.zeros_like(op)
    up[1:, :] = op[1:, :] & ~op[:-1, :]
    rim = left | up
    rc = np.array(pal("dream_05")[:3], np.uint8)
    a[rim, :3] = rc
    wc = np.array(pal("yard_06")[:3], np.uint8)  # a dim rose-amber pane, nowhere near the danger colours
    a[warm & ~rim, :3] = wc
    return Image.fromarray(a, "RGBA")


def soft_calm(cv: Canvas, y0: int, y1: int, fade_in: int, fade_out: int, dark: float, desat: float) -> None:
    """kit.calm_band with a soft edge at BOTH ends (kit.calm_band stops dead at y1: a visible bar): rows y0..y1 are pulled toward one cool dark
    value (value x dark, saturation x (1 - desat)) by a weight that rises over fade_in rows and falls over fade_out rows; re-snapped to the palette."""
    a = np.asarray(cv.im).copy().astype(np.float32)
    Hh = a.shape[0]
    ys = np.arange(Hh, dtype=np.float32)
    w = np.clip((ys - y0) / max(1, fade_in), 0, 1) * np.clip((y1 - ys) / max(1, fade_out), 0, 1)
    w = w * w * (3 - 2 * w)  # smoothstep
    rgb = a[..., :3] / 255.0
    L = (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2])[..., None]
    cool = np.concatenate([L * 0.82, L * 0.82, L * 1.1], axis=-1)
    k = (desat * w)[:, None, None]
    out = rgb * (1 - k) + cool * k
    out = out * (1 - (1 - dark) * w)[:, None, None]
    a[..., :3] = np.clip(out * 255, 0, 255)
    cv.im = kit.snap(Image.fromarray(a.astype(np.uint8), "RGBA"))
    cv.px = cv.im.load()


def finish(cv: Canvas) -> Image.Image:
    return alpha01(cv.im)


def save_layer(im: Image.Image, rid: str, layer: str, script: str, pieces: list[str]) -> None:
    p = OUT / rid / f"{layer}{SUF()}.png"
    p.parent.mkdir(parents=True, exist_ok=True)
    base = OUT / rid / f"{layer}.png"
    if R26 and base.exists():  # a polished take writes only the layers it changed (the room falls back to the Run 25 layer)
        from PIL import ImageChops
        if ImageChops.difference(Image.open(base).convert("RGBA"), im.convert("RGBA")).getbbox(alpha_only=False) is None:
            p.unlink(missing_ok=True)
            return
    im.save(p)
    kit.record(p, script, pieces)


def preview(rid: str, far: Image.Image, mid: Image.Image, play: Image.Image, room_w: int, cam_x: int, name: str = "") -> Image.Image:
    """The three layers as the game shows them at camera x (the IntroBackdrop's parallax: left - k * (width - 640))."""
    span = max(1, room_w - 640)
    k = min(max(cam_x / span, 0.0), 1.0)
    out = Image.new("RGBA", (640, 360), (18, 16, 26, 255))
    for im in (far, mid):
        px = round(cam_x - k * (im.width - 640))
        out.alpha_composite(im.crop((cam_x - px, 0, cam_x - px + 640, 360)) if im.width >= 640 else im, (0, 0))
    out.alpha_composite(play.crop((cam_x, 0, cam_x + 640, 360)), (0, 0))
    return out


# ================================================================== room 1: the yard (a ruined cloister yard under a dusk sky)
def yard() -> None:
    r = room_of("yard")
    rw, fy = int(r["width"]), int(r["floor_y"])
    # ---- far: the dusk sky, cool violet above, a warm rose-peach glow low; storm banks lit from under; the academy's towers far off
    FW = 920
    cv = Canvas(FW, H)
    # (Run 22 C probe: the hero on a ledge or the column read 19-28 against the bright peach mid-sky; the glow now lives low, behind the arcades,
    # and the sky above it stays a deeper dusk: the hero's body is darker than the sky he stands in front of)
    glow(cv, ["dream_01", "dream_02", "dream_02", "dream_03", "dream_04", "yard_05", "yard_06", "yard_07", "yard_08"], 600, 300, 380, 100, 300, power=1.9, k=0.5)
    stars(cv, 46, 120, 5)
    clouds(cv, [("pl_cloud_bank", -90, 20, 0.6, 11, False), ("pl_cloud_bank", 520, 56, 0.62, 3, True), ("pl_cloud_puff", 300, 150, 0.6, 5, False),
                ("pl_cloud_storm", 700, 132, 0.66, 9, False), ("pl_cloud_tower", 40, 150, 0.6, 21, False), ("pl_cloud_bank", 410, 206, 0.68, 17, True)],
           ["yard_06"])
    # (Run 22 lead: the tower's lit top read as a lighter rectangle against the sky. The calm band is laid over the sky and clouds FIRST; the far
    # buildings are pasted after it, already hazed to the sky's own value: one even, quiet silhouette a step above the dusk, no bright stone, no
    # vertical gradient inside it, windows as dim warm specks)
    sky = os.environ.get("YARD_SKY26", "0") == "1"  # Run 26 (the Build 1 critic, worst frame 3: a flat near-black band with a hard top edge
    # at y ~151 and a flat dark block slicing the church; GG list 5): the calm band fades in over 110 rows (was 44) and stops at dark 0.30
    # (was 0.22), and the spires piece (its rectangular backing read as a box low left) is gone. Shipped OFF (F2 WORLD > R26 YARD SKY): no judge
    if sky:
        soft_calm(cv, 120, 266, 110, 30, dark=0.30, desat=0.62)
    else:
        soft_calm(cv, 120, 266, 44, 30, dark=0.22, desat=0.62)  # the calm, cool band behind the fighters (and the hero on a ledge): the sky there is quiet (Run 24 C: 0.33 -> 0.22, the ledge read 42.6 < 45)
    twr = hazed("pl_towers2", 0.74, "dream_03", gain=0.52, only=("dream_", "yard_0", "gate_0", "belltower_0", "night", "ink", "lavender", "ichor_1"))
    twr = tower_lights(twr)
    cv.paste(twr, 470, 300 - twr.height + 6)
    if not sky:
        spi = hazed("pl_spires", 0.72, "dream_03", gain=0.5, crop=(0, 0, 320, 96), only=("dream_", "yard_0", "gate_0", "belltower_0", "night", "ink"))
        cv.paste(spi, 40, 214)
    cv.im = cv.im.copy()
    cv.px = cv.im.load()
    far = finish(cv)
    if sky:
        far.save(OUT / "yard" / "far_r26sky.png")
        print("  yard: wrote far_r26sky.png (F2 R26 YARD SKY)")
        return
    # ---- mid: the garden wall (the calm band, dark, rows 268-360) with the ruined cloister arcades standing on it, sky through the arches
    MW = 1200
    cm = Canvas(MW, H)
    wall_top = 268
    kit.ashlar(cm, 0, wall_top, MW, H - wall_top, ["gate_01", "gate_02", "gate_02", "gate_03"], course=12, seed=22, base=1, quiet=True)
    cm.rect(0, wall_top, MW, 1, c("gate_05"))
    cm.rect(0, wall_top + 1, MW, 1, c("gate_04"))
    cm.rect(0, wall_top + 2, MW, 2, c("gate_02"))
    for x in range(0, MW, 56):  # a coping of square merlons, broken here and there
        if (x // 56) % 5 != 3:
            cm.rect(x, wall_top - 5, 36, 5, c("gate_03"))
            cm.rect(x, wall_top - 5, 36, 1, c("gate_05"))
    arc_names = ["pl22_yarcade_0", "pl22_yarcade_1", "pl22_yarcade_2", "pl22_yarcade_3"]
    xs = [-20, 130, 392, 540, 800, 940, 1090]
    for i, x in enumerate(xs):
        a = sn(arc_names[(i * 3 + 1) % 4], gain=0.32, gamma=1.1, flip=(i % 2 == 1))
        bb = a.getchannel("A").getbbox()
        cm.paste(a, x, wall_top - 5 - (bb[3] if bb else a.height) + (bb[1] if False else 0))
    # a broken tower stub to the far left and the right (kit pier) for depth
    mid = finish(cm)
    # calm: the band behind the fighters (rows 268-320) is dark by construction; the arcades above are dimmed
    # ---- play: the floor, the platforms, the props, the doors, the shrine
    cp = Canvas(rw, H)
    floor_layer(cp, [f"pl22_yfloor_{i}" for i in range(7)], [0, 4, 1, 6, 2, 5, 3, 0, 6, 4, 2, 1], 0, rw, fy, gain=0.85, joint=("ink", "gate_04", "gate_01"))
    man = Manifest("yard", r)
    man.plates = {"far": FW, "mid": MW}
    yard_avoid = [[150 - 42, 286, 84, 36], [704 - 30, 266, 60, 56], [1052 - 45, 280, 90, 42]]  # the stubs and the fountain (placed below)
    for i, (px_, py_, pw, kind) in enumerate(r["platforms"]):
        im, ox, oy = platform_art(kind, px_, py_, pw, i, flip=(i % 2 == 1), gain=0.62 if kind == "column" else 0.85)
        if R26:  # Run 26: a column lies on its rubble, a ledge stands on a broken pier (both reach the floor)
            sup = rubble_bed(cp, im, ox, oy, fy, i) if kind == "column" else -1
            if kind == "ledge":
                px0, pw0, pt0 = ledge_pier(cp, im, ox, oy, fy, i, yard_avoid)
                man.structure("ledge:pier", "pier", "play", [px0, pt0, pw0, fy + 1 - pt0], {"kind": "floor", "y": fy})
        else:
            sup = column_support(cp, im, ox, oy, fy, i) if kind == "column" else -1
        cp.paste(im, ox, oy)
        man_platform(man, im, ox, oy, py_, kind, sup)
    # Run 25 C1: three pieces, each in the open (Run 24: four, two of the wall stubs half under a column and a ledge, every stub p90 0.456 in the
    # fighters' lane): a broken wall stub by the gate, the dry fountain under the high ledge, a second (different) stub before the shrine
    man.stand(cp, sn("pl22_ywall_0", gain=0.55, gamma=1.05), "pl22_ywall_0", 150, fy, "floor", "ruin", sink=2)
    man.stand(cp, sn("pl22_yfount_0", gain=0.72, gamma=1.05), "pl22_yfount_0", 704, fy, "floor", "fountain", sink=2)
    man.stand(cp, sn("pl22_ywall_4", gain=0.55, gamma=1.05, flip=True), "pl22_ywall_4", 1052, fy, "floor", "ruin", sink=2)
    man_door(man, cp, door_piece("pl19_double_door_0", 0.8), "pl19_double_door_0", int(r["exit_x"]) + 8, fy, True)
    man_door(man, cp, door_piece("pl19_arch_bay_3", 0.7), "pl19_arch_bay_3", 28, fy, False)
    yard_braziers(man, cp, fy)
    plinth(cp, int(r["shrine_x"]), fy)
    man_shrine(man, int(r["shrine_x"]), fy)
    reward_altar(man, cp, r, fy)  # Run 25 C3: the room's reward altar (data reward_x; lane A's pickup floats over it)
    play = finish(cp)
    if R26:  # the fallen columns' tan-gold capitals: ember (gold means parry only; the strict check)
        play, n = ember_gold(play, [e["rect"] for e in man.items if (e.get("class") == "light" or "light" in e) and e["layer"] == "play"])
        print("  yard: gold -> ember px", n)
    man.write(fname=f"props{SUF()}.json")
    pcs = ["pl22_yfloor_0..6", "pl22_yarcade_0..3", "pl22_ywall_0/4", "pl22_yfount_0", "pl22_ycolumn_0/1", "pl_cloud_bank", "pl_cloud_puff", "pl_cloud_storm",
           "pl_cloud_tower", "pl_cloud_wisp", "pl_towers2", "pl_spires", "pl19_double_door_0", "pl19_arch_bay_3", "code: ledge, garden wall, plinth, sky gradient"]
    save_layer(far, "yard", "far", "tools/r22/c_rooms.py yard", pcs)
    save_layer(mid, "yard", "mid", "tools/r22/c_rooms.py yard", pcs)
    save_layer(play, "yard", "play", "tools/r22/c_rooms.py yard", pcs)
    PROOF.mkdir(parents=True, exist_ok=True)
    for cx in (0, 400, rw - 640):
        preview("yard", far, mid, play, rw, cx).convert("RGB").save(PROOF / f"yard_preview_{cx}.png")
    print("yard: far", far.size, "mid", mid.size, "play", play.size)


# ================================================================== room 2: the gallery (an academy library, candle-lit, two tiers of shelves)
def wood_dado(cv: Canvas, y0: int, w: int, ramp_n: list[str], rail: list[str]) -> None:
    """The calm band: dark panelled wood from y0 to the floor line (320), a moulded rail on top (the landing room's dado, in wood)."""
    for y in range(y0, 320):
        for x in range(w):
            cv.put(x, y, kit_ramp(ramp_n, 0.3 + 0.3 * ((y - y0) / (320 - y0)), x, y))
    cv.rect(0, y0, w, 1, c(rail[0]))
    cv.rect(0, y0 + 1, w, 1, c(rail[1]))
    cv.rect(0, y0 + 2, w, 1, c("ink"))
    for x in range(8, w, 40):
        cv.rect(x, y0 + 8, 32, 1, c(ramp_n[-1]))
        cv.rect(x, y0 + 8, 1, 320 - y0 - 14, c(ramp_n[-1]))
        cv.rect(x + 1, 314, 32, 1, c("ink"))
        cv.rect(x + 32, y0 + 9, 1, 320 - y0 - 14, c("ink"))


def lit_wood_dado(cv: Canvas, y0: int, w: int, fl: int) -> None:
    """Run 23 C (item 4, the critic: "the whole room is one dark purple and the hero is a small grey figure on a grey wall"): the landing room's lit
    wainscot (tools/r22/c_landing.py) in the library's wood. A cool stone ground a step up from near-black, bevelled panels with leather-wood
    faces lit from the rail down (an ordered dither, no translucency), a lit moulded rail, a skirting; the band's mean luminance ~22 -> ~40."""
    for y in range(y0, fl):
        for x in range(w):
            t = (y - y0) / (fl - y0)
            cv.put(x, y, kit.ramp_at(["gate_01", "gate_02", "gate_03"], 0.8 - 0.4 * t, x, y))
    cv.rect(0, y0, w, 1, c("gate_06"))
    cv.rect(0, y0 + 1, w, 1, c("gate_05"))
    cv.rect(0, y0 + 2, w, 1, c("leather_dark"))
    cv.rect(0, y0 + 3, w, 1, c("ink"))
    for x in range(8, w, 40):  # panels: a bevelled wood face, lit left / top, shadowed right / bottom
        top, bot = y0 + 8, fl - 9
        cv.rect(x, top, 32, bot - top, c("gate_03"))
        for yy in range(top + 1, bot - 1):  # the light falls from the rail: warm wood at the top of the face, an ordered-dither fade to stone
            t2 = (yy - top) / max(1, bot - top)
            for xx in range(x + 2, x + 30):
                cv.put(xx, yy, kit_ramp(["gate_03", "leather_dark"], 0.95 - 0.6 * t2, xx, yy))  # i23c: a gentler fade (his legs on lit wood too)
        cv.rect(x + 4, top + 4, 24, 1, c("gate_02"))  # a raised inner field: its shadowed top / left edge, its lit bottom / right edge
        cv.rect(x + 4, top + 4, 1, bot - top - 8, c("gate_02"))
        cv.rect(x + 4, bot - 4, 24, 1, c("gate_04"))
        cv.rect(x + 27, top + 4, 1, bot - top - 8, c("gate_04"))
        cv.rect(x, top, 32, 1, c("gate_05"))
        cv.rect(x, top, 1, bot - top, c("gate_04"))
        cv.rect(x + 31, top, 1, bot - top, c("gate_02"))
        cv.rect(x + 1, bot - 1, 31, 1, c("gate_02"))
        cv.rect(x, bot, 33, 1, c("ink"))
    cv.rect(0, fl - 7, w, 5, c("gate_03"))  # the skirting
    cv.rect(0, fl - 7, w, 1, c("gate_04"))
    cv.rect(0, fl - 2, w, 2, c("ink"))


def kit_ramp(names: list[str], v: float, x: int, y: int) -> tuple:
    return ramp(names, v, x, y)


def glow_pool(cv: Canvas, cx: int, cy: int, r: int, warm: list[str]) -> None:
    """A pool of candle light on a wall: inside r each pixel steps up a ramp colour by an ordered dither (no translucency): the lit stone gets
    warmer toward the middle. Works on the opaque pixels only."""
    px = cv.px
    for y in range(max(0, cy - r), min(cv.h, cy + r)):
        for x in range(max(0, cx - r), min(cv.w, cx + r)):
            d = math.hypot(x - cx, (y - cy) * 1.2) / r
            if d >= 1.0 or px[x, y][3] == 0:
                continue
            k = (1.0 - d) ** 1.6
            if k * 3 > kit.bayer4(x, y) * 3:  # dithered: denser toward the middle
                r0, g0, b0, _ = px[x, y]
                w = warm[min(len(warm) - 1, int(k * len(warm)))]
                wr, wg, wb, _ = c(w)
                px[x, y] = (min(255, (r0 + wr) // 2 + 6), min(255, (g0 + wg) // 2), min(255, (b0 + wb) // 2), 255)


def gallery() -> None:
    r = room_of("gallery")
    rw, fy = int(r["width"]), int(r["floor_y"])
    FW, DADO = 880, 256  # Run 23 i23c: the lit band 52 -> 64 px tall (the critic: his head sat on the dark wall above a 268 rail)
    cv = Canvas(FW, H)
    kit.ashlar(cv, 0, 0, FW, H, ["gate_01", "gate_02", "gate_02", "gate_03"], course=12, seed=41, base=1, quiet=True)
    vault = sn("pl_vault", gain=0.55, gamma=1.1)
    for i, x in enumerate(range(-60, FW, 320)):
        cv.paste(vault if i % 2 == 0 else vault.transpose(Image.FLIP_LEFT_RIGHT), x, -30)
    vb = -30 + vault.height
    cv.rect(0, vb - 2, FW, 1, c("gate_03"))
    cv.rect(0, vb - 1, FW, 2, c("gate_04"))
    cv.rect(0, vb + 1, FW, 2, c("ink"))
    kinds = ["shelves", "window", "shelves", "shelves", "window"]
    for k, kind in enumerate(kinds):
        x = 24 + k * 172
        if kind == "shelves":
            lo = bbox_crop(sn(f"pl22_lshelf_{(k * 3 + 1) % 4}", gain=0.8, gamma=1.1, flip=(k % 2 == 1)))
            up = bbox_crop(sn(f"pl22_lshelf_{(k * 3 + 2) % 4}", gain=0.62, gamma=1.1, flip=(k % 2 == 0)))
            cv.paste(lo, x + 8, DADO - lo.height)
            cv.paste(up, x + 8, DADO - lo.height - up.height + 6)
        else:
            g = sn("pl_lancet", gain=0.62, gamma=1.1).crop((0, 8, 96, 208))
            cv.paste(g, x + 8, DADO - 204)
            cv.rect(x + 4, DADO - 6, 104, 6, c("gate_04"))  # the sill
            cv.rect(x + 4, DADO - 6, 104, 1, c("gate_06"))
    lit_wood_dado(cv, DADO, FW, fy)  # Run 23 C item 4 (was wood_dado: the band behind the fighters read ~22 of 255, the hero lost on it)
    kit.calm_band(cv, DADO - 70, DADO, dark=0.85, desat=0.35, fade=70)
    cv.im = cv.im.copy()
    cv.px = cv.im.load()
    cv.rect(0, 320, FW, H - 320, c("ink"))
    far = finish(cv)
    # ---- mid: the nave's piers (tall, dark, a lit edge) and the chandeliers hanging from the vault on chains
    MW = 1060
    cm = Canvas(MW, H)
    man = Manifest("gallery", r)
    man.plates = {"far": FW, "mid": MW}
    from c_props import light_anchor
    for k, kind in enumerate(kinds):  # the lancets: part of the wall plate, the glass a light source (lane L)
        if kind == "window":
            x = 24 + k * 172 + 8
            la = light_anchor(far.crop((x, DADO - 204, x + 96, DADO - 4)), x, DADO - 204, warm=False)
            if la:
                la["kind"] = "window"
            man.add("pl_lancet", "window", "window", "far", [x, DADO - 204, 96, 200], {"kind": "wall", "y": DADO - 6}, la, None, "structure")
    pier = bbox_crop(sn("pl_pier", gain=0.5, gamma=1.1))
    for i, x in enumerate((96, 392, 700, 990)):  # the nave's piers: architecture (structure: its rhythm may repeat)
        cm.paste(pier if i % 2 == 0 else pier.transpose(Image.FLIP_LEFT_RIGHT), x - pier.width // 2, 322 - pier.height)
        man.structure("pl_pier", "pier", "mid", [x - pier.width // 2, 322 - pier.height, pier.width, pier.height], {"kind": "floor", "y": 322})
    for i, (x, ln) in enumerate(((246, 46), (548, 64), (846, 40))):  # the chandeliers on chains from the vault: candle light (lane L)
        ch = bbox_crop(sn(f"pl20_chand_{(i * 3 + 1) % 8}", gain=0.75, gamma=1.05))
        for yy in range(0, ln):
            cm.put(x, yy, c("gate_04") if yy % 2 else c("gate_03"))
        man.hang(cm, ch, f"pl20_chand_{(i * 3 + 1) % 8}", x, ln, "chain", "chandelier", layer="mid", light="candle")
    mid = finish(cm)
    # ---- play
    cp = Canvas(rw, H)
    floor_layer(cp, [f"pl22_lfloor_{i}" for i in range(6)], [1, 3, 0, 4, 2, 5, 3, 1, 0, 4], 0, rw, fy, gain=0.78, joint=("ink", "gate_04", "gate_01"), no_red=True, fill_under="gate_01", clean=R26)
    for i, (px_, py_, pw, kind) in enumerate(r["platforms"]):
        im, ox, oy = platform_art(kind, px_, py_, pw, i, flip=(i % 2 == 1), gain=0.8)
        cp.paste(im, ox, oy)
        man_platform(man, im, ox, oy, py_, kind)
    # Run 25 C1: two reading desks, each in the open (Run 24: the second stood under the last balcony)
    man.stand(cp, sn("pl22_ldesk_0", gain=0.7, gamma=1.05), "pl22_ldesk_0", 478, fy, "floor", "desk", sink=2, light="candle")
    man.stand(cp, sn("pl22_ldesk_3", gain=0.7, gamma=1.05), "pl22_ldesk_3", 1062, fy, "floor", "desk", sink=2, light="candle")
    man_door(man, cp, door_piece("pl19_double_door_2", 0.8), "pl19_double_door_2", int(r["exit_x"]) + 8, fy, True)
    man_door(man, cp, door_piece("pl19_double_door_1", 0.7, True), "pl19_double_door_1", 34, fy, False)
    plinth(cp, int(r["shrine_x"]), fy)
    man_shrine(man, int(r["shrine_x"]), fy)
    reward_altar(man, cp, r, fy)  # Run 25 C3: the room's reward altar (data reward_x; lane A's pickup floats over it)
    play = finish(cp)
    if R26:  # the balconies' painted candle flames: ember, not gold (the desks' candles are light items: kept)
        play, n = ember_gold(play, [e["rect"] for e in man.items if e.get("class") == "light" and e["layer"] == "play"])
        print("  gallery: gold -> ember px", n)
        far, n2 = ember_gold(far, [])  # the shelves' painted candles on the wall plate (no light lists them; detect.py: gallery_left 611,174)
        print("  gallery far: gold -> ember px", n2)
    man.write(fname=f"props{SUF()}.json")
    pcs = ["pl22_lfloor_0..5", "pl22_lbalc_0..4", "pl22_lshelf_0..3", "pl22_ldesk_0/3", "pl_vault", "pl_lancet", "pl_pier", "pl20_chand_*", "pl19_double_door_1/2",
           "code: wood dado, glow pools, plinth, ashlar wall"]
    for layer, im in (("far", far), ("mid", mid), ("play", play)):
        save_layer(im, "gallery", layer, "tools/r22/c_rooms.py gallery", pcs)
    PROOF.mkdir(parents=True, exist_ok=True)
    for cx in (0, 320, rw - 640):
        preview("gallery", far, mid, play, rw, cx).convert("RGB").save(PROOF / f"gallery_preview_{cx}.png")
    print("gallery: far", far.size, "mid", mid.size, "play", play.size)


# ================================================================== room 3: the bell loft (a timber belfry, storm light through the louvres)
def planks(cv: Canvas, x0: int, y0: int, w: int, h: int, cols: list[str], seed: int) -> None:
    """Vertical boards: each its own dark value, a shadow joint, a lit edge on some, the odd knot."""
    rng = random.Random(seed)
    x = x0
    while x < x0 + w:
        bw = rng.choice((12, 14, 16, 18))
        col = cols[rng.randrange(len(cols))]
        for xx in range(x, min(x + bw, x0 + w)):
            for yy in range(y0, y0 + h):
                edge = xx == x + bw - 1
                cv.put(xx, yy, c("ink") if edge else c(col))
        if rng.random() < 0.6:
            cv.rect(x, y0, 1, h, c(cols[-1]))
        for _ in range(rng.randrange(0, 3)):
            ky = rng.randrange(y0 + 6, y0 + h - 6)
            cv.rect(x + bw // 2 - 1, ky, 2, 3, c("ink"))
        x += bw


def beam_h(cv: Canvas, x0: int, y: int, w: int, th: int, lit: str = "leather_mid", body: str = "leather_dark") -> None:
    cv.rect(x0, y, w, th, c(body))
    cv.rect(x0, y, w, 1, c(lit))
    cv.rect(x0, y + th - 1, w, 1, c("ink"))
    for x in range(x0 + 6, x0 + w - 6, 36):  # iron bolts
        cv.rect(x, y + th // 2 - 1, 2, 2, c("gate_05"))


DECK_CLUTTER = {0: ((60, 0, 128, 30), -60), 1: ((86, 0, 126, 46), -44), 2: ((80, 0, 124, 30), -50), 3: ((46, 0, 74, 48), -30), 4: ((64, 0, 128, 28), -62)}


def deck_strips() -> list[tuple[str, tuple | None]]:
    """Run 25 C1: the loft's deck strips with their painted clutter cleaned (each clutter box filled with the same rows of plank `dx` to its
    left: the boards run along the deck, so the rows continue). Returns [(strip name, None)] for the cleaned strips 0, 1, 3, 4 (written beside the
    pieces as <name>_c25.png, removed after the floor is laid), then the rope coil's and the sacks' original strips with their item's box."""
    out: list[tuple[str, tuple | None]] = []
    for i in (0, 1, 3, 4):
        a = np.asarray(Image.open(SRC / f"pl22_tfloor_{i}.png").convert("RGBA")).copy()
        o = a.copy()
        (x0, y0, x1, y1), dx = DECK_CLUTTER[i]
        a[y0:y1, x0:x1] = o[y0:y1, x0 + dx:x1 + dx]
        Image.fromarray(a, "RGBA").save(SRC / f"pl22_tfloor_{i}_c25.png")
        out.append((f"pl22_tfloor_{i}_c25", None))
    for i, piece in ((1, "deck:rope_coil"), (4, "deck:sacks")):
        (x0, y0, x1, y1), dx = DECK_CLUTTER[i]
        out.append((f"pl22_tfloor_{i}", (piece, (x0, y0, x1, y1))))
    return out


def loft() -> None:
    r = room_of("loft")
    rw, fy = int(r["width"]), int(r["floor_y"])
    FW, DADO = 800, 268
    cv = Canvas(FW, H)
    planks(cv, 0, 0, FW, H, ["ink", "gate_01", "gate_01", "gate_02", "gate_02", "gate_03"], 7)
    louvres: list[tuple[str, int, int, Image.Image]] = []
    for k, x in enumerate((38, 228, 418, 608)):
        lv = bbox_crop(sn(f"pl22_tlouvre_{(k * 3 + 1) % 4}", gain=0.7, gamma=1.05, flip=(k % 2 == 1)))
        cv.paste(lv, x, 76 + (k % 2) * 14)
        louvres.append((f"pl22_tlouvre_{(k * 3 + 1) % 4}", x, 76 + (k % 2) * 14, lv))
    beam_h(cv, 0, 44, FW, 14, lit="gate_05", body="gate_03")  # (Run 22 lead: the ceiling beam ran right behind the hint line, y 4-20: it sits below it now)
    beam_h(cv, 0, 232, FW, 12, lit="gate_05", body="gate_03")
    for x in (0, 266, 532):  # braces from the beams down into the wall
        for i in range(0, 56):
            cv.rect(x + i, 58 + i, 6, 2, c("gate_03"))
            cv.rect(x + i, 36 + i, 6, 1, c("gate_03"))
    # the calm band: dark close planks behind the fighters
    for y in range(DADO, 320):
        for x in range(FW):
            cv.put(x, y, kit_ramp(["ink", "gate_01", "gate_02", "gate_03"], 0.38 + 0.3 * ((y - DADO) / (320 - DADO)), x, y) if (x // 14) % 5 else c("gate_01"))
    cv.rect(0, DADO, FW, 1, c("gate_04"))
    cv.rect(0, DADO + 1, FW, 2, c("ink"))
    kit.calm_band(cv, DADO - 60, DADO, dark=0.85, desat=0.35, fade=60)
    soft_calm(cv, 96, 212, 30, 30, dark=0.72, desat=0.3)  # Run 24 C: the hero on the top beam (y 160) read 44.0 < 45 against the louvres' light
    cv.im = cv.im.copy()
    cv.px = cv.im.load()
    cv.rect(0, 320, FW, H - 320, c("ink"))
    far = finish(cv)
    man = Manifest("loft", r)
    man.plates = {"far": FW, "mid": 1000}
    from c_props import light_anchor
    for name, x, y, lv in louvres:  # the louvred windows: part of the wall plate, the storm light through them a light source (lane L's shafts)
        la = light_anchor(lv, x, y, warm=False)
        if la:
            la["kind"] = "window"
        man.add(name, "window", "window", "far", [x, y, lv.width, lv.height], {"kind": "wall", "y": y + lv.height}, la, None, "structure")
    # ---- mid: (Run 25 C1) one headstock beam across the whole loft and the three bells hanging from it (Run 24: the two side bells floated on
    # nothing); the lanterns moved to the play picture (a light source on a parallax plate would slide away from its light)
    MW = 1000
    cm = Canvas(MW, H)
    beam_h(cm, 0, 40, MW, 16, lit="leather_mid", body="leather_dark")
    man.hang(cm, sn("pl22_tbell_2", gain=0.7, gamma=1.05, flip=True), "pl22_tbell_2", 120, 56, "beam", "bell", layer="mid")
    man.hang(cm, sn("pl22_tbell_1", gain=0.85, gamma=1.05), "pl22_tbell_1", 470, 56, "beam", "bell", layer="mid")
    man.hang(cm, sn("pl22_tbell_0", gain=0.7, gamma=1.05).crop((8, 11, 88, 116)), "pl22_tbell_0", 840, 56, "beam", "bell", layer="mid")
    mid = finish(cm)
    # ---- play
    cp = Canvas(rw, H)
    # Run 25 C1: the deck strips carried their own clutter (sacks, coal, two lanterns, a rope coil, a chair: nine things in 1120 px, the same
    # sacks every 640 px, two lanterns lying on the floor with their glow). The strips are cleaned (the clutter painted over with the same
    # rows of plank beside it) and only two things stay, each once: the rope coil and the sacks (deck items in the manifest)
    clean = deck_strips()
    order = [0, 2, 4, 3, 1, 0, 5, 2, 3]  # 0-3 the cleaned strips 0, 1, 3, 4; 4 the rope coil's strip, 5 the sacks' strip (C3: the sacks under the
    # lantern, clear of the reward altar before the door)
    floor_layer(cp, [n for n, _ in clean], order, 0, rw, fy, gain=0.8, joint=("ink", "gate_03", "gate_01"), key_bg=False)
    for n, _ in clean:
        if n.endswith("_c25"):
            (SRC / (n + ".png")).unlink()
    for slot, idx in enumerate(order):
        item = clean[idx][1]
        if item:
            piece, (bx0, by0, bx1, by1) = item
            man.add(piece, "deck_item", "deck_item", "play", [slot * 128 + bx0, fy + by0, bx1 - bx0, by1 - by0], {"kind": "deck", "y": fy})
    for i, (px_, py_, pw, kind) in enumerate(r["platforms"]):
        im, ox, oy = platform_art(kind, px_, py_, pw, i, flip=(i % 2 == 1), gain=0.85)
        if R26 and os.environ.get("LOFT_RODS", "0") == "1":  # take 1 (the critic: rods through the bells): the strict check's red case
            bb = im.getchannel("A").getbbox() or (0, 0, im.width, im.height)
            bells = [(e["rect"][0], e["rect"][2]) for e in man.items if e["rule"] == "bell"]
            xs = rod_xs(ox + bb[0], ox + bb[2], oy + bb[1], bells, (1000 - 640) / (rw - 640), [280 + 5, 840 + 5], [48, 208, 368, 480, 32])
            hang_chains(cp, im, ox, oy, 0, xs)
            for x in xs:
                man.structure("ledge:rods", "rods", "play", [x, 0, 2, oy + bb[1]], {"kind": "ceiling", "y": 0})
        elif R26:  # Run 26 take 2 (GG's frames: the beams floated; the critic: rods crossed the bells): each beam stands on two timber posts
            for r_ in beam_posts(cp, im, ox, oy, fy, [e["rect"] for e in man.items if e["rule"] == "deck_item"]):
                man.structure("ledge:pier", "pier", "play", r_, {"kind": "floor", "y": fy})
        cp.paste(im, ox, oy)
        man_platform(man, im, ox, oy, py_, kind)
    for lx in (280, 840):  # the loft's lamps: an iron cage with a warm window on a chain from the roof, over open floor, above the lane
        lan = Canvas(11, 162)
        for yy in range(0, 150):
            lan.put(5, yy, c("gate_04") if yy % 2 else c("gate_03"))
        lan.rect(1, 150, 9, 11, c("gate_02"))
        lan.rect(2, 152, 7, 7, c("ichor_1"))
        lan.rect(4, 154, 3, 3, c("umbra_3"))
        lan.rect(0, 149, 11, 2, c("gate_05"))
        e = man.hang(cp, lan.im, "lantern", lx, 0, "ceiling", "lantern", light="lantern")
        e["light"].update({"x": lx, "y": 155, "at": [lx, 155], "box": [lx - 3, 152, 7, 7]})
    man_door(man, cp, door_piece("pl19_door_leaf", 0.7), "pl19_door_leaf", int(r["exit_x"]) + 8, fy, True)
    man_door(man, cp, door_piece("pl19_door_leaf", 0.6, True), "pl19_door_leaf_entry", 40, fy, False)
    reward_altar(man, cp, r, fy)  # Run 25 C3: the room's reward altar (data reward_x; lane A's pickup floats over it)
    play = finish(cp)
    man.write(fname=f"props{SUF()}.json")
    pcs = ["pl22_tfloor_0/1/3/4 (cleaned)", "pl22_tbeam_0/1", "pl22_tlouvre_0..3", "pl22_tbell_0/1/2", "pl19_door_leaf", "code: planks, beams, braces, lanterns, calm band"]
    for layer, im in (("far", far), ("mid", mid), ("play", play)):
        save_layer(im, "loft", layer, "tools/r22/c_rooms.py loft", pcs)
    PROOF.mkdir(parents=True, exist_ok=True)
    for cx in (0, 240, rw - 640):
        preview("loft", far, mid, play, rw, cx).convert("RGB").save(PROOF / f"loft_preview_{cx}.png")
    print("loft: far", far.size, "mid", mid.size, "play", play.size)


# ================================================================== room 4: the cistern (a flooded undercroft, teal light, a gap in the floor)
def brick_wall(cv: Canvas, x0: int, y0: int, w: int, h: int, cols: list[str], seed: int, bw: int = 22, bh: int = 9) -> None:
    """Running-bond brick: each brick its own value from `cols`, a mortar line (cols[0]) round it, rows offset by half a brick."""
    rng = random.Random(seed)
    y = y0
    row = 0
    while y < y0 + h:
        x = x0 - (bw // 2 if row % 2 else 0) - rng.randrange(0, 4)
        while x < x0 + w:
            col = cols[rng.randrange(1, len(cols))]
            for yy in range(y, min(y + bh, y0 + h)):
                for xx in range(max(x, x0), min(x + bw, x0 + w)):
                    mortar = yy == y + bh - 1 or xx == x + bw - 1
                    cv.put(xx, yy, c(cols[0]) if mortar else c(col))
            x += bw
        y += bh
        row += 1


def light_shaft(cv: Canvas, x0: int, y0: int, y1: int, w: int, slant: float, col: str, strength: float) -> None:
    """A shaft of light from a grate in the vault: a slanted band, drawn as an ordered dither that thins toward its foot (no translucency)."""
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0)
        x_l = int(x0 + slant * (y - y0))
        for x in range(x_l, x_l + w):
            edge = min(x - x_l, x_l + w - 1 - x) / (w / 2)
            dens = strength * (1.0 - t) ** 1.4 * min(1.0, edge * 2.2)
            if dens * 4 > kit.bayer4(x, y) * 4 and 0 <= x < cv.w:
                cv.put(x, y, c(col))


def column_round(cv: Canvas, cx: int, y0: int, y1: int, w: int, shades: list[str]) -> None:
    """A round column: vertical shading across its width (lit from the left), a capital and a base, a few drip streaks."""
    half = w // 2
    for x in range(cx - half, cx + half):
        u = (x - (cx - half)) / (w - 1)
        k = min(len(shades) - 1, int((1.0 - u) ** 1.2 * len(shades) * 0.95))
        for y in range(y0 + 12, y1 - 10):
            cv.put(x, y, c(shades[k]))
    for x in range(cx - half - 4, cx + half + 4):  # capital
        cv.rect(x, y0, 1, 12, c(shades[min(len(shades) - 1, 1 + (x - cx + half + 4) % 2)]))
    cv.rect(cx - half - 4, y0, w + 8, 1, c(shades[-1]))
    cv.rect(cx - half - 4, y0 + 11, w + 8, 1, c("ink"))
    cv.rect(cx - half - 3, y1 - 10, w + 6, 10, c(shades[1]))  # base
    cv.rect(cx - half - 3, y1 - 10, w + 6, 1, c(shades[-1]))
    for dx in (-half // 2, half // 3):  # drip streaks
        for y in range(y0 + 20, y1 - 14, 3):
            if (y // 3 + dx) % 3:
                cv.put(cx + dx, y, c(shades[0]))


def cistern() -> None:
    r = room_of("cistern")
    rw, fy = int(r["width"]), int(r["floor_y"])
    FW, DADO = 860, 268
    teal = ["hollow_01", "hollow_02", "hollow_02", "hollow_03"]
    cv = Canvas(FW, H)
    brick_wall(cv, 0, 0, FW, H, teal, 52)
    for x in range(-40, FW, 156):  # the vault: round arches along the top, dark inside, a lit rim
        for yy in range(0, 78):
            half = int(60 * math.sqrt(max(0.0, 1.0 - ((78 - yy) / 78.0) ** 2))) if yy < 78 else 60
            for xx in range(x + 78 - half, x + 78 + half):
                cv.put(xx, yy, c("hollow_01") if (xx + yy) % 5 else c("hollow_02"))
            cv.put(x + 78 - half, yy, c("hollow_04"))
            cv.put(x + 78 + half - 1, yy, c("hollow_03"))
    for k, x in enumerate((70, 316, 566)):  # light shafts through the vault's grates
        light_shaft(cv, x, 0, 262, 34, 0.35, "hollow_08" if k != 1 else "hollow_07", 0.55)
    arches = ["pl22_ccolon_0", "pl22_ccolon_1", "pl22_ccolon_3", "pl22_ccolon_0", "pl22_ccolon_3"]
    for k, x in enumerate((20, 190, 360, 530, 700)):
        a = bbox_crop(sn(arches[k], gain=0.62, gamma=1.1, flip=(k % 2 == 1)))
        cv.paste(a, x + 8, DADO - a.height + 2)
    for y in range(DADO, 320):  # the calm band: dark wet brick down to the water line
        for x in range(FW):
            cv.put(x, y, ramp(["hollow_01", "hollow_02", "hollow_03"], 0.28 + 0.3 * ((y - DADO) / (320 - DADO)), x, y))
    brick_wall(cv, 0, DADO, FW, 320 - DADO, ["hollow_01", "hollow_02", "hollow_02", "hollow_03"], 9, bw=34, bh=8)
    cv.rect(0, DADO, FW, 1, c("hollow_04"))
    cv.rect(0, DADO + 1, FW, 1, c("hollow_03"))
    soft_calm(cv, 110, 268, 40, 24, dark=0.62, desat=0.4)
    cv.im = cv.im.copy()
    cv.px = cv.im.load()
    far = finish(cv)
    # ---- mid: three round columns with iron bands, a pipe across the top, hanging chains
    MW = 1000
    cm = Canvas(MW, H)
    for x in (150, 520, 860):
        column_round(cm, x, 0, 322, 34, ["hollow_02", "hollow_03", "hollow_04", "hollow_05", "hollow_06"])
    cm.rect(0, 30, MW, 6, c("gate_03"))  # an iron pipe
    cm.rect(0, 30, MW, 1, c("gate_06"))
    cm.rect(0, 35, MW, 1, c("ink"))
    for x in range(40, MW, 90):
        cm.rect(x, 28, 4, 10, c("gate_04"))
    for x, ln in ((330, 70), (700, 52)):
        for yy in range(36, 36 + ln):
            cm.put(x, yy, c("gate_05") if (yy // 2) % 2 else c("gate_03"))
        cm.rect(x - 3, 36 + ln, 7, 8, c("gate_03"))
    mid = finish(cm)
    # ---- play: the floor in two pieces round the gap, the water in the gap, the slabs, doors, the shrine
    cp = Canvas(rw, H)
    gaps = r.get("gaps", [])
    gx0, gx1 = int(gaps[0][0]), int(gaps[0][1])
    order = [0, 3, 1, 5, 2, 6, 4, 0, 5, 1]
    floor_layer(cp, [f"pl22_cfloor_{i}" for i in range(7)], order, 0, gx0, fy, gain=0.85, joint=("ink", "hollow_04", "hollow_01"), key_bg=False)
    left = cp.im.copy()
    cp2 = Canvas(rw, H)
    floor_layer(cp2, [f"pl22_cfloor_{i}" for i in range(7)], order[3:], gx1, rw, fy, gain=0.85, joint=("ink", "hollow_04", "hollow_01"), key_bg=False)
    cp.im.alpha_composite(cp2.im.crop((gx1, 0, rw, H)), (gx1, 0))
    cp.px = cp.im.load()
    cp.im.paste((0, 0, 0, 0), (gx0, fy, gx1, H))  # the gap itself: clear, then the channel
    cp.px = cp.im.load()
    wat = sn("pl22_cwater_1", gain=0.8, gamma=1.0).crop((0, 0, gx1 - gx0, 48))
    cp.paste(wat, gx0, fy)
    for yy in range(fy + 48, H):  # (the channel's foot, in case the strip is shorter than the picture)
        for xx in range(gx0, gx1):
            cp.put(xx, yy, c("hollow_02"))
    man = Manifest("cistern", r)
    man.plates = {"far": FW, "mid": MW}
    for k, x in enumerate((70, 316, 566)):  # the sky shafts through the vault's grates (far plate): lane L's shafts
        col = pal("hollow_08" if k != 1 else "hollow_07")
        man.add("code:light_shaft", "window", "window", "far", [x, 0, 34 + int(0.35 * 262), 262], {"kind": "wall", "y": 262},
                {"kind": "shaft", "x": x + 17, "y": 0, "colour": "#%02x%02x%02x" % col[:3], "box": [x, 0, 34, 8], "px": 0, "slant": 0.35, "length": 262},
                None, "structure")
    cis_avoid = [[gx0 - 2, 0, gx1 - gx0 + 4, H], [int(r["shrine_x"]) - 16, fy - 40, 32, 40], [int(r["exit_x"]) - 30, 0, 80, H]]
    for i, (px_, py_, pw, kind) in enumerate(r["platforms"]):
        im, ox, oy = platform_art(kind, px_, py_, pw, i, flip=(i % 2 == 1), gain=0.9)
        sup = -1
        if R26:  # Run 26 (GG's frames: the slabs read as floating rubble): each slab stands on a pier of the cistern's own foundation stone
            px0, pw0, pt0 = ledge_pier(cp, im, ox, oy, fy, i, cis_avoid, strip=f"pl22_cfloor_{(i * 2 + 1) % 7}", gain=0.85, dark=0.6, key_bg=False)
            man.structure("ledge:pier", "pier", "play", [px0, pt0, pw0, fy + 1 - pt0], {"kind": "floor", "y": fy})
        cp.paste(im, ox, oy)
        man_platform(man, im, ox, oy, py_, kind, sup)
    # Run 25 C1: the cistern keeps no standing props (its idea is the gap and the water; Run 24 had none either)
    man_door(man, cp, door_piece("pl19_double_door_3", 0.8), "pl19_double_door_3", int(r["exit_x"]) + 8, fy, True)
    man_door(man, cp, door_piece("pl19_arch_bay_0", 0.7, True), "pl19_arch_bay_0", 28, fy, False)
    plinth(cp, int(r["shrine_x"]), fy)
    man_shrine(man, int(r["shrine_x"]), fy)
    reward_altar(man, cp, r, fy)  # Run 25 C3: the room's reward altar (data reward_x; lane A's pickup floats over it)
    play = finish(cp)
    man.write(fname=f"props{SUF()}.json")
    pcs = ["pl22_cfloor_0..6", "pl22_ccolon_0/1/3", "pl22_cslab_0/1/2", "pl22_cwater_1", "pl19_double_door_3", "pl19_arch_bay_0",
           "code: brick wall, vault, light shafts, round columns, pipe, chains, plinth"]
    for layer, im in (("far", far), ("mid", mid), ("play", play)):
        save_layer(im, "cistern", layer, "tools/r22/c_rooms.py cistern", pcs)
    PROOF.mkdir(parents=True, exist_ok=True)
    for cx in (0, 360, rw - 640):
        preview("cistern", far, mid, play, rw, cx).convert("RGB").save(PROOF / f"cistern_preview_{cx}.png")
    print("cistern: far", far.size, "mid", mid.size, "play", play.size)


# ================================================================== Run 24 room 5: the chapel (the academy's chapel at night: moonlit lancets, candles)
def no_brass(im: Image.Image) -> Image.Image:
    """The chapel floor strip's brass inlay (a yellow line) goes cool steel: gold means parry only."""
    a = np.asarray(im.convert("RGBA")).copy()
    rgb = a[..., :3].astype(int)
    yel = (a[..., 3] > 0) & (rgb[..., 0] > rgb[..., 2] + 30) & (rgb[..., 1] > rgb[..., 2] + 10)
    lum = (0.3 * rgb[..., 0] + 0.59 * rgb[..., 1] + 0.11 * rgb[..., 2]) / 255.0
    st = [pal(n)[:3] for n in ("gate_03", "gate_04", "gate_05", "gate_06")]
    idx = np.clip((lum * 5.0).astype(int) - 1, 0, 3)
    for y, x in zip(*np.nonzero(yel)):
        a[y, x, :3] = st[idx[y, x]]
    return Image.fromarray(a, "RGBA")


def chapel() -> None:
    r = room_of("chapel")
    rw, fy = int(r["width"]), int(r["floor_y"])
    FW, DADO = 960, 256
    cv = Canvas(FW, H)
    kit.ashlar(cv, 0, 0, FW, H, ["gate_01", "gate_02", "gate_02", "gate_03"], course=12, seed=73, base=1, quiet=True)
    vault = sn("pl_vault", gain=0.5, gamma=1.1)
    for i, x in enumerate(range(-40, FW, 320)):
        cv.paste(vault if i % 2 == 0 else vault.transpose(Image.FLIP_LEFT_RIGHT), x, -34)
    vb = -34 + vault.height
    cv.rect(0, vb - 2, FW, 1, c("gate_03"))
    cv.rect(0, vb - 1, FW, 2, c("gate_04"))
    cv.rect(0, vb + 1, FW, 2, c("ink"))
    # the bays: moonlit lancets (cool), a side chapel's arcade between them (dark), one warm window in the middle (the candle side)
    bays = ["lancet", "arcade", "warm", "arcade", "lancet", "arcade"]
    for k, kind in enumerate(bays):
        x = 12 + k * 156
        if kind in ("lancet", "warm"):
            g = sn("pl_lancet" if kind == "lancet" else "pl_glass_c", gain=0.62 if kind == "lancet" else 0.5, gamma=1.1).crop((0, 8, 96 if kind == "lancet" else 112, 230))
            cv.paste(g, x + 30, DADO - 226)
            cv.rect(x + 26, DADO - 6, 104, 6, c("gate_04"))  # the sill
            cv.rect(x + 26, DADO - 6, 104, 1, c("gate_06"))
        else:
            ar = bbox_crop(sn(f"pl24_charcade_{(k // 2) % 2}", gain=0.55, gamma=1.1, flip=(k % 4 == 3)))
            cv.paste(ar, x + 78 - ar.width // 2, DADO - ar.height)
    for k, x in enumerate((60, 684)):  # moonlight down from the lancets onto the wainscot, an ordered dither (no translucency)
        light_shaft(cv, x, 64, DADO, 36, 0.42, "dream_04", 0.3)
    lit_wood_dado(cv, DADO, FW, fy)  # the calm band behind the fighters: the gallery's lit wainscot (its readability fix), the chapel's oak
    kit.calm_band(cv, DADO - 70, DADO, dark=0.85, desat=0.35, fade=70)
    cv.im = cv.im.copy()
    cv.px = cv.im.load()
    # (Run 25 C1: the two warm glow pools are gone: they lit the mid plate's candle stands, which moved to the play picture; lane L's banded
    # lights now give the candles their light from the props manifest)
    cv.rect(0, 320, FW, H - 320, c("ink"))
    far = finish(cv)
    man = Manifest("chapel", r)
    man.plates = {"far": FW, "mid": 1180}
    for k, kind in enumerate(bays):  # the windows: part of the wall plate, the glass a light source for shafts (lane L)
        if kind in ("lancet", "warm"):
            x = 12 + k * 156 + 30
            gw = 96 if kind == "lancet" else 112
            g = far.crop((x, DADO - 226, x + gw, DADO - 6))
            from c_props import light_anchor
            la = light_anchor(g, x, DADO - 226, warm=(kind == "warm"))
            if la:
                la["kind"] = "window"
            man.add("pl_lancet" if kind == "lancet" else "pl_glass_c", "window", "window", "far", [x, DADO - 226, gw, 220], {"kind": "wall", "y": DADO - 6}, la, None,
                    "structure")
    # ---- mid: (Run 25 C1) only the banners on their rails: the candle stands and the statues stood on a parallax plate, so they slid over the
    # floor and under the ledges as the camera moved, one every 290 px; they are placed once each on the play picture now
    MW = 1180
    cm = Canvas(MW, H)
    banner = bbox_crop(sn("pl_banner", gain=0.6, gamma=1.05))
    for x in (300, 880):
        for xx in range(x - 30, x + 30):
            cm.put(xx, 46, c("gate_04"))
        man.hang(cm, banner, "pl_banner", x, 48, "chain", "banner", layer="mid")
        man.items[-1]["surface"]["y"] = 47  # the rail's row is 46: the banner's rod hangs under it
    mid = finish(cm)
    # ---- play: the nave floor, the tribunes, the pews, the altar, the doors
    cp = Canvas(rw, H)
    names = [f"pl24_chfloor_{i}" for i in (0, 2, 3, 4, 5)]  # (strip 1's backing does not key clear: its surface row reads 0)
    for n in names:  # the brass inlay to steel before the strips are laid (a temp copy beside the piece, read by floor_layer)
        im = no_brass(Image.open(SRC / (n + ".png")).convert("RGBA"))
        im.save(SRC / (n + "_nb.png"))
    floor_layer(cp, [n + "_nb" for n in names], [0, 3, 1, 4, 2, 0, 3, 1, 4, 2, 1, 3], 0, rw, fy, gain=0.82, joint=("ink", "gate_04", "gate_01"))
    for n in names:
        (SRC / (n + "_nb.png")).unlink()
    for i, (px_, py_, pw, kind) in enumerate(r["platforms"]):
        im, ox, oy = platform_art(kind, px_, py_, pw, i, flip=(i % 2 == 1), gain=0.85)
        cp.paste(im, ox, oy)
        man_platform(man, im, ox, oy, py_, kind)
    # Run 25 C1: six pieces, each once, each by its rule, every one in the open between two tribunes (Run 24: three pews, one under a tribune,
    # the altar under the last tribune, and the mid plate's stand / statue pair every 290 px). Left to right: a statue niche by the door, pews,
    # a candle stand, a statue, pews, the altar before the way on.
    man.stand(cp, sn("pl_niche", gain=0.5, gamma=1.1), "pl_niche", 132, fy, "floor", "niche", light="candle")
    man.stand(cp, sn("pl24_chpews_0", gain=0.6, gamma=1.05), "pl24_chpews_0", 366, fy, "floor", "pews")
    man.stand(cp, sn("pl_candelabra", gain=0.62, gamma=1.05), "pl_candelabra", 616, fy, "floor", "candle_stand", light="candelabrum")
    man.stand(cp, sn("pl_statue", gain=0.5, gamma=1.1), "pl_statue", 881, fy, "floor", "statue")
    man.stand(cp, sn("pl24_chpews_1", gain=0.6, gamma=1.05, flip=True), "pl24_chpews_1", 1141, fy, "floor", "pews")
    man.stand(cp, sn("pl24_chaltar_0", gain=0.5, gamma=1.05), "pl24_chaltar_0", 1392, fy, "floor", "altar", light="candle")
    man_door(man, cp, door_piece("pl19_double_door_1", 0.8), "pl19_double_door_1", int(r["exit_x"]) + 8, fy, True)
    man_door(man, cp, door_piece("pl19_arch_bay_3", 0.7, True), "pl19_arch_bay_3", 28, fy, False)
    reward_altar(man, cp, r, fy)  # Run 25 C3: the room's reward altar (data reward_x; lane A's pickup floats over it)
    play = finish(cp)
    man.write(fname=f"props{SUF()}.json")
    pcs = ["pl24_chfloor_0..5", "pl24_chledge_0/1", "pl24_charcade_0/1", "pl24_chpews_0/1", "pl24_chaltar_0", "pl_vault", "pl_lancet", "pl_glass_c",
           "pl_candelabra", "pl_statue", "pl_niche", "pl_banner", "pl19_double_door_1", "pl19_arch_bay_3", "code: ashlar wall, light shafts, lit wainscot"]
    for layer, im in (("far", far), ("mid", mid), ("play", play)):
        save_layer(im, "chapel", layer, "tools/r22/c_rooms.py chapel", pcs)
    PROOF.mkdir(parents=True, exist_ok=True)
    for cx in (0, 440, rw - 640):
        preview("chapel", far, mid, play, rw, cx).convert("RGB").save(PROOF / f"chapel_preview_{cx}.png")
    print("chapel: far", far.size, "mid", mid.size, "play", play.size)


# ================================================================== Run 24 room 6: the processional (the calm walk to the Hall's door; the yard's and
# the loft's own pieces rearranged, no new art): a roofed walk along the garden wall under the night sky, the loft's beams overhead, the great door
def walk_roof(cv: Canvas, x_end: int, posts: list[int], fy: int) -> None:
    """The Processional's timber roof (the loft's beam, braces and lanterns) on the room's own layer, so it ends exactly where the Hall's wall begins:
    the beam stops on a stepped stone corbel set into the buttress pier; each lantern's warm light pools on the flagstones under it."""
    # Run 26: the beam runs on into the pier (the caller re-pastes the pier over its end: no corbel left in the sky) and the posts stand on
    # the walk line on their stone bases (Run 25: on the garden wall's top, 52 px above the floor he walks on)
    beam_h(cv, 0, 28, x_end + (24 if R26 else 0), 14, lit="leather_mid", body="leather_dark")
    if not R26:
        for k in range(4):  # the corbel: three stepped stones under the beam's end, lit on top
            cv.rect(x_end - 4 - k * 3, 42 + k * 4, 8 + k * 3, 4, c("gate_03"))
            cv.rect(x_end - 4 - k * 3, 42 + k * 4, 8 + k * 3, 1, c("gate_05"))
    base_y = fy - 18 if R26 else 250
    for x in posts:  # timber posts on stone bases: a lit left edge, grain, a dark right edge; braces up to the beam
        cv.rect(x - 2, base_y, 16, 18, c("gate_03"))
        cv.rect(x - 2, base_y, 16, 1, c("gate_05"))
        cv.rect(x + 13, base_y + 1, 1, 17, c("ink"))
        for yy in range(42, base_y):
            for xx in range(x, x + 12):
                u = xx - x
                col = "leather_mid" if u < 2 else ("ink" if u == 11 else ("gate_02" if u >= 9 else "leather_dark"))
                if 2 <= u < 9 and (yy * 7 + u * 13) % 23 == 0:
                    col = "gate_02"  # the grain
                cv.put(xx, yy, c(col))
        for side in (-1, 1):
            for i in range(0, 34):
                bx = x + (12 + i if side > 0 else -i - 4)
                cv.rect(bx, 76 - i, 4, 3, c("leather_dark"))
                cv.put(bx, 76 - i, c("leather_mid"))
        lx = x + 6
        cv.rect(lx - 4, 160, 9, 11, c("gate_02"))
        cv.rect(lx - 3, 162, 7, 7, c("ichor_1"))
        cv.rect(lx - 1, 164, 3, 3, c("umbra_3"))
        cv.rect(lx - 5, 159, 11, 2, c("gate_05"))
        cv.rect(lx + 6, 150, 1, 10, c("gate_04"))
        glow_pool(cv, lx, fy + 6, 30, ["leather_dark", "leather_dark", "leather_mid"])


def dry_rain(im: Image.Image) -> Image.Image:
    """A kit piece's painted rain streaks (1 px light lines brighter than both side neighbours, bluish, joined to a neighbour) painted out with
    the average of their neighbours: the Processional's night is clear."""
    a = np.asarray(im.convert("RGBA")).astype(int)
    L = a[..., 0] * 0.3 + a[..., 1] * 0.59 + a[..., 2] * 0.11
    m = np.zeros(L.shape, bool)
    m[:, 1:-1] = (L[:, 1:-1] - L[:, :-2] > 14) & (L[:, 1:-1] - L[:, 2:] > 14)
    m &= a[..., 2] >= a[..., 0]
    n = np.zeros_like(m)
    n[1:, 1:] |= m[:-1, :-1]
    n[1:, :-1] |= m[:-1, 1:]
    n[:-1, 1:] |= m[1:, :-1]
    n[:-1, :-1] |= m[1:, 1:]
    n[1:, :] |= m[:-1, :]
    n[:-1, :] |= m[1:, :]
    b = a.copy()
    for y, x in zip(*np.nonzero(m & n)):
        b[y, x, :3] = (a[y, x - 1, :3] + a[y, x + 1, :3]) // 2
    return Image.fromarray(b.astype(np.uint8), "RGBA")


# the portal's two painted wall lamps, in the portal picture's own px (x from its left, y from its top): flame centre and the lit glass box
# (measured: the warm glass pixels L > 0.45 of pl19_portal as pasted, 15 Nov)
PORTAL_LAMPS = [(48, 116, (42, 112, 12, 10)), (207, 116, (201, 112, 13, 10))]


def processional() -> None:
    r = room_of("processional")
    rw, fy = int(r["width"]), int(r["floor_y"])
    FW = 820
    cv = Canvas(FW, H)
    # the yard's sky later in the night: the glow gone cool and low, more stars, the academy's towers nearer
    glow(cv, ["dream_01", "dream_01", "dream_02", "dream_02", "dream_03", "dream_04", "yard_05", "yard_06"], 520, 300, 420, 90, 300, power=2.2, k=0.42)
    stars(cv, 80, 150, 11)
    clouds(cv, [("pl_cloud_bank", -60, 34, 0.55, 13, True), ("pl_cloud_puff", 430, 70, 0.6, 7, False)], ["dream_05"])  # (Run 25, GG 15:20: the wisp's piece showed a dark hard-edged box: gone)
    soft_calm(cv, 120, 266, 44, 30, dark=0.33, desat=0.58)
    twr = hazed("pl_towers2", 0.6, "dream_03", gain=0.55, only=("dream_", "yard_0", "gate_0", "belltower_0", "night", "ink", "lavender", "ichor_1"))
    twr = tower_lights(twr)
    cv.paste(twr, 300, 300 - twr.height + 6)
    cv.im = cv.im.copy()
    cv.px = cv.im.load()
    far = finish(cv)
    # ---- mid: the yard's garden wall with its arcades, and the loft's timber roof over the walk (beams, braces, a lantern)
    MW = 1000
    cm = Canvas(MW, H)
    wall_top = 268
    kit.ashlar(cm, 0, wall_top, MW, H - wall_top, ["gate_01", "gate_02", "gate_02", "gate_03"], course=12, seed=31, base=1, quiet=True)
    cm.rect(0, wall_top, MW, 1, c("gate_05"))
    cm.rect(0, wall_top + 1, MW, 1, c("gate_04"))
    cm.rect(0, wall_top + 2, MW, 2, c("gate_02"))
    for i, x in enumerate((60, 330, 600, 870)):
        a = sn(f"pl22_yarcade_{(i * 2 + 1) % 4}", gain=0.3, gamma=1.1, flip=(i % 2 == 0))
        bb = a.getchannel("A").getbbox()
        cm.paste(a, x, wall_top - 5 - (bb[3] if bb else a.height))
    mid = finish(cm)
    # ---- play: the yard's flagstones, two of its fallen columns, its fountain, the shrine, and the Hall's great door
    cp = Canvas(rw, H)
    floor_layer(cp, [f"pl22_yfloor_{i}" for i in range(7)], [2, 5, 0, 3, 6, 1, 4, 2], 0, rw, fy, gain=0.82, joint=("ink", "gate_04", "gate_01"))
    man = Manifest("processional", r)
    man.plates = {"far": FW, "mid": MW}
    for i, (px_, py_, pw, kind) in enumerate(r["platforms"]):
        im, ox, oy = platform_art(kind, px_, py_, pw, i, flip=(i % 2 == 0), gain=0.6)
        if R26:  # Run 26: the column lies on its rubble (the judge: the blocks read as stilts)
            sup = rubble_bed(cp, im, ox, oy, fy, i) if kind == "column" else -1
        else:
            sup = column_support(cp, im, ox, oy, fy, i) if kind == "column" else -1
        cp.paste(im, ox, oy)
        man_platform(man, im, ox, oy, py_, kind, sup)
    # Run 25 C1: the dry fountain between the two columns, in the open (Run 24: it and a fallen column stub each half under a column; the lead,
    # 15 Nov: the stub by the gate "reads as a leftover corpse": gone)
    man.stand(cp, sn("pl22_yfount_0", gain=0.7, gamma=1.05), "pl22_yfount_0", 410, fy, "floor", "fountain", sink=2)
    # THE door (the flow critic: "the Processional's door should read as the Hall's gate"): the Hall's front wall closes the walk, full height
    # (coursed stone up to the roof), its great portal (statues, lanterns, a deep arch) centred on the way on; the room's own light opens in it
    gx = int(r["exit_x"]) + 8
    portal = kit.snap(dry_rain(kit.load_piece("pl19_portal")).crop((0, 0, 256, 200)), gain=0.85, gamma=1.05)
    x0 = gx - 128
    kit.ashlar(cp, x0, 0, 256, fy - 200 + 2, ["gate_01", "gate_02", "gate_02", "gate_03"], course=12, seed=19, base=1, quiet=True)
    top = kit.snap(kit.load_piece("pl20_facade_top").crop((40, 0, 296, 128)), gain=0.62, gamma=1.1)  # the Hall's gable and rose window over the portal
    cp.paste(top, x0, fy - 200 + 2 - 128 + 4)
    cp.rect(x0, 0, 2, fy, c("gate_05"))  # the wall's lit left edge (the moon is behind him)
    cp.rect(x0 + 2, 0, 1, fy, c("ink"))
    cp.paste(portal, x0, fy - 200 + 2)
    for i in range(6):  # its foot: a contact shadow on the flagstones in front of the wall, an ordered dither thinning outward
        for xx in range(x0 - 10, x0 + 256):
            if 0 <= xx < cp.w and (xx + i) % (i + 2) == 0:
                cp.put(xx, fy + 1 + i // 2, c("ink"))
    pier = bbox_crop(sn("pl_pier", gain=0.6, gamma=1.1))  # the Hall's buttress pier closes the wall's left edge (no cut against the sky)
    cp.paste(pier, x0 - pier.width // 2 + 6, fy + 2 - pier.height)
    posts = [160, 480]  # Run 25 C1: 320 px apart (one lantern per screen; Run 24: 140 / 440, the fountain under the second post's lantern)
    walk_roof(cp, x0 - pier.width // 2 + 2, posts, fy)
    if R26:  # Run 26 (the judge: "a small grey block near the right-hand pillar"): the beam runs on behind the pier (no corbel steps in the sky)
        cp.paste(pier, x0 - pier.width // 2 + 6, fy + 2 - pier.height)
    for x in posts:  # the lanterns hang from each post's bracket (drawn by walk_roof): lane L's warm lights
        lx = x + 6
        man.add("lantern", "lantern", "lantern", "play", [lx - 5, 150, 12, 21], {"kind": "beam", "y": 150},
                {"kind": "lantern", "x": lx, "y": 165, "colour": "#9b4f17", "box": [lx - 3, 162, 7, 7], "px": 0}, None, "light")
    man.structure("pl19_portal", "door", "play", [x0, fy - 198, 256, 198], {"kind": "floor", "y": fy},
                  {"kind": "door", "x": gx, "y": fy - 60, "colour": "#e8b070", "box": [gx - 30, fy - 120, 60, 120], "px": 0})
    for lx, ly, box in PORTAL_LAMPS:  # Run 25 (lane L's ask): the two warm wall lamps painted on the portal, flanking it
        man.structure("pl19_portal:lamp", "lamp", "play", [x0 + box[0], fy - 198 + box[1], box[2], box[3]], {"kind": "wall", "y": fy},
                      {"kind": "lamp", "x": x0 + lx, "y": fy - 198 + ly, "colour": "#ca9166", "box": [x0 + box[0], fy - 198 + box[1], box[2], box[3]], "px": 0})
    man_door(man, cp, door_piece("pl19_arch_bay_3", 0.7), "pl19_arch_bay_3", 28, fy, False)
    if "shrine_x" in r:
        plinth(cp, int(r["shrine_x"]), fy)
        man_shrine(man, int(r["shrine_x"]), fy)
    reward_altar(man, cp, r, fy)  # Run 25 C3: the room's reward altar (data reward_x; lane A's pickup floats over it)
    play = finish(cp)
    if R26:  # the fallen columns' tan-gold capitals: ember (gold means parry only; the strict check)
        play, n = ember_gold(play, [e["rect"] for e in man.items if (e.get("class") == "light" or "light" in e) and e["layer"] == "play"])
        print("  processional: gold -> ember px", n)
    man.write(fname=f"props{SUF()}.json")
    pcs = ["pl22_yfloor_0..6", "pl22_yarcade_0..3", "pl22_ycolumn_0/1", "pl22_yfount_0", "pl22_ywall_2", "pl_cloud_bank", "pl_cloud_puff", "pl_cloud_wisp",
           "pl_towers2", "pl19_portal", "pl20_facade_top", "pl_pier", "pl19_arch_bay_3", "code: sky gradient, garden wall, the loft's beams, timber posts, lanterns, glow pools, plinth, the Hall's front wall"]
    for layer, im in (("far", far), ("mid", mid), ("play", play)):
        save_layer(im, "processional", layer, "tools/r22/c_rooms.py processional", pcs)
    PROOF.mkdir(parents=True, exist_ok=True)
    for cx in (0, 200, rw - 640):
        preview("processional", far, mid, play, rw, cx).convert("RGB").save(PROOF / f"processional_preview_{cx}.png")
    print("processional: far", far.size, "mid", mid.size, "play", play.size)


ROOMS = {"yard": yard, "gallery": gallery, "cistern": cistern, "loft": loft, "chapel": chapel, "processional": processional}


def main() -> None:
    global R26
    R26 = "--r26" in sys.argv
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    which = args[0] if args else "all"
    for rid, fn in ROOMS.items():
        if which in ("all", rid):
            fn()
            if R26 and rid in ALT_ONLY:  # a take the blind pair split on: kept for GG's choice under its own suffix, not played by ROOM POLISH
                for nm in ("far", "mid", "play"):
                    p = OUT / rid / f"{nm}_r26.png"
                    if p.exists():
                        p.replace(OUT / rid / f"{nm}_r26alt.png")
                pj = OUT / rid / "props_r26.json"
                if pj.exists():
                    pj.replace(OUT / rid / "props_r26alt.json")
                print(" ", rid, "-> _r26alt (GG's choice; ROOM POLISH keeps the Run 25 room)")


if __name__ == "__main__":
    main()
