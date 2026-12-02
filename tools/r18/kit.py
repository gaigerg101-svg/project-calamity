#!/usr/bin/env python3
"""Run 18 lane C: the modular kit. Original pieces drawn in code at native density (1 px = 1 game px), in art/palette.json colours,
alpha 0/255. No source picture of any kind is read here: every piece is geometry (gothic arches, piers, lancets, tracery, ashlar,
balustrades, ribs) plus seeded value variation. The scene scripts (tools/r18/hall.py, cloister.py, fall.py) compose the pieces
into the arena layers (art/arenas/<phase>/<stage>/<layer>.png). Each piece takes a value ramp (dark -> light) so the same piece
sits at any depth: far = the darkest, narrowest ramp; the play layer = the cleanest edges.

    python tools/r18/kit.py        writes a sheet of every piece to proofs/r18/c/kit_sheet.png (1x and 3x)
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]

P = {  # art/palette.json names used by the kit
    "ink": "#0b0912", "night": "#1a1526", "dusk": "#2e2742", "cloth_mid": "#4a4166", "lavender": "#766c98", "steel": "#b5b4d0",
    "bone_tan": "#b8a58a", "desire_wine": "#5a1e2e", "ferrum_1": "#4e1030", "ichor_1": "#8a4410", "umbra_2": "#bf5700",
    "dream_01": "#1c1838", "dream_02": "#2a2450", "dream_03": "#3b3368", "dream_04": "#50467f", "dream_05": "#685b94",
    "bt_01": "#0d1024", "bt_02": "#131833", "bt_03": "#1a2142", "bt_04": "#222b54", "bt_05": "#2c3764", "bt_06": "#394572", "bt_07": "#4a577f",
    "yard_01": "#17122b", "yard_02": "#221a3d", "yard_03": "#31244f", "yard_04": "#443060", "yard_05": "#5b3d6e",
    "gate_01": "#13121c", "gate_02": "#1d1b29", "gate_03": "#292636", "gate_04": "#383345", "gate_05": "#4b4357", "gate_06": "#5f5465",
    "gate_07": "#75646f",
}


def c(name: str) -> tuple[int, int, int, int]:
    h = P.get(name, name).lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


CLEAR = (0, 0, 0, 0)

# value ramps per depth (dark -> light). FAR stays inside night..dusk; MID adds cloth_mid; NEAR is a silhouette with a moonlit rim.
RAMP_FAR = ["gate_01", "yard_01", "dream_01", "yard_02", "dream_02"]
RAMP_MID = ["ink", "gate_02", "yard_02", "dream_02", "dream_03", "dream_04"]
RAMP_NEAR = ["ink", "gate_01", "gate_02", "yard_02", "dream_03", "dream_04"]
GLASS_FAR = ["bt_02", "bt_03", "bt_04", "dream_02", "yard_03"]
GLASS_MID = ["bt_03", "bt_04", "bt_05", "dream_03", "yard_04", "bt_06"]


class Canvas:
    def __init__(self, w: int, h: int, fill=CLEAR) -> None:
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w, h), fill)
        self.px = self.im.load()

    def put(self, x: int, y: int, col) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = col if isinstance(col, tuple) else c(col)

    def get(self, x: int, y: int):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[x, y]
        return CLEAR

    def rect(self, x: int, y: int, w: int, h: int, col) -> None:
        col = col if isinstance(col, tuple) else c(col)
        for yy in range(max(0, y), min(self.h, y + h)):
            for xx in range(max(0, x), min(self.w, x + w)):
                self.px[xx, yy] = col

    def paste(self, piece: "Canvas | Image.Image", x: int, y: int) -> None:
        im = piece.im if isinstance(piece, Canvas) else piece
        self.im.alpha_composite(im, (x, y)) if (x >= 0 and y >= 0 and x + im.width <= self.w and y + im.height <= self.h) else self._paste_clip(im, x, y)
        self.px = self.im.load()

    def _paste_clip(self, im: Image.Image, x: int, y: int) -> None:
        sx0, sy0 = max(0, -x), max(0, -y)
        sx1, sy1 = min(im.width, self.w - x), min(im.height, self.h - y)
        if sx1 <= sx0 or sy1 <= sy0:
            return
        crop = im.crop((sx0, sy0, sx1, sy1))
        self.im.alpha_composite(crop, (x + sx0, y + sy0))

    def save(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        a = self.im.copy()
        al = a.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
        a.putalpha(al)
        a.save(path)


def bayer4(x: int, y: int) -> float:
    m = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
    return (m[y & 3][x & 3] + 0.5) / 16.0


def ramp_at(ramp: list[str], v: float, x: int = 0, y: int = 0, dither: bool = True) -> tuple:
    """v 0..1 along the ramp, ordered-dithered between neighbouring steps (a fixed 4x4 Bayer on world coordinates)."""
    v = min(max(v, 0.0), 1.0) * (len(ramp) - 1)
    i = int(v)
    f = v - i
    if i >= len(ramp) - 1:
        return c(ramp[-1])
    if dither and f > bayer4(x, y):
        return c(ramp[i + 1])
    return c(ramp[i] if (not dither and f < 0.5) or dither else ramp[i + 1])


# ---------------- shapes ----------------
def lancet_halfwidth(w: int, h: int, y: int, spring: int) -> float:
    """Half-width of an equilateral pointed arch opening of width w at row y (0 = apex), springing at row `spring` from the top."""
    hw = w / 2.0
    if y >= spring:
        return hw
    # each side is an arc of radius w centred on the opposite springer
    dy = spring - y
    r = float(w)
    if dy >= r:
        return 0.0
    return max(0.0, math.sqrt(r * r - dy * dy) - hw)


def arch_spring(w: int) -> int:
    """Rows from the apex of an equilateral pointed arch of width w to its springing line."""
    return int(round(math.sqrt(w * w - (w / 2.0) ** 2)))


def ashlar(cv: Canvas, x0: int, y0: int, w: int, h: int, ramp: list[str], course: int = 8, seed: int = 1, base: int = 2,
           mask=None, quiet: bool = False) -> None:
    """Coursed stone: mortar in ramp[0], blocks ramp[base] with a lit top row and the odd block a step up or down.
    quiet: long blocks, joints only one step darker, no lit rows (a background wall that must not read as brick)."""
    if quiet:
        _ashlar_quiet(cv, x0, y0, w, h, ramp, course, seed, base)
        return
    rng = random.Random(seed)
    y = y0
    row = 0
    while y < y0 + h:
        ch = course
        x = x0 - (rng.randint(0, 20) if row % 2 else 0)
        while x < x0 + w:
            bw = rng.choice((14, 18, 22, 26, 30))
            shade = base + rng.choice((0, 0, 0, 0, 1, -1))
            shade = min(max(shade, 1), len(ramp) - 1)
            for yy in range(y, min(y + ch, y0 + h)):
                for xx in range(max(x, x0), min(x + bw, x0 + w)):
                    if mask is not None and not mask(xx, yy):
                        continue
                    if yy == y + ch - 1 or xx == x + bw - 1:
                        col = c(ramp[max(0, shade - 2)])
                    elif yy == y and shade + 1 < len(ramp) and rng.random() < 0.6:
                        col = c(ramp[shade + 1]) if (xx + yy) % 3 else c(ramp[shade])
                    else:
                        col = c(ramp[shade])
                    cv.put(xx, yy, col)
            x += bw
        y += ch
        row += 1


def _ashlar_quiet(cv: Canvas, x0: int, y0: int, w: int, h: int, ramp: list[str], course: int, seed: int, base: int) -> None:
    rng = random.Random(seed)
    y = y0
    row = 0
    while y < y0 + h:
        x = x0 - rng.randint(0, 60)
        while x < x0 + w:
            bw = rng.choice((44, 56, 68, 80))
            shade = base
            for yy in range(y, min(y + course, y0 + h)):
                for xx in range(max(x, x0), min(x + bw, x0 + w)):
                    joint = yy == y + course - 1 or xx == x + bw - 1
                    if joint and (xx + yy) % 5 == 0:
                        joint = False  # a broken, worn joint
                    cv.put(xx, yy, c(ramp[max(0, shade - 1)]) if joint else c(ramp[shade]))
            x += bw
        y += course
        row += 1


def lancet(w: int, h: int, glass: list[str], frame: list[str], seed: int = 3, mullions: int = 1, lit: float = 0.5,
           rose: bool = True) -> Canvas:
    """A tall pointed window: a moulded frame (2 px), stained glass in diamond quarries with lead lines, mullions, a foiled head."""
    cv = Canvas(w, h)
    rng = random.Random(seed)
    sp = arch_spring(w)
    ink = c(frame[0])
    for y in range(h):
        hw = lancet_halfwidth(w, h, y, sp)
        if hw <= 0:
            continue
        x0 = int(round(w / 2 - hw))
        x1 = int(round(w / 2 + hw))
        for x in range(x0, x1):
            d = min(x - x0, x1 - 1 - x, y if y < 3 else 99, h - 1 - y)
            if d <= 0:
                cv.put(x, y, ink)
            elif d == 1:
                cv.put(x, y, c(frame[2]) if x < w / 2 else c(frame[1]))  # the moulding: lit left reveal, shadowed right
            elif d == 2:
                cv.put(x, y, c(frame[1]))
            else:
                # glass: a vertical value gradient (lighter high), panes of one colour per quarry, lead lines on the diamond grid
                gx, gy = x - w // 2, y
                q = 6
                lead = ((gx + gy) % q == 0) or ((gx - gy) % q == 0)
                if lead:
                    cv.put(x, y, ink)
                    continue
                pane = ((gx + gy) // q, (gx - gy) // q)
                rr = random.Random(hash(pane) ^ seed)
                v = (1.0 - y / h) * lit + rr.random() * 0.35
                idx = min(len(glass) - 1, int(v * (len(glass) - 0.01)))
                cv.put(x, y, c(glass[idx]))
    # mullions (stone bars) and a transom near the springing
    for m in range(1, mullions + 1):
        mx = int(round(w * m / (mullions + 1)))
        for y in range(sp // 2 + 2, h - 2):
            if cv.get(mx, y)[3]:
                cv.put(mx - 1, y, c(frame[1]))
                cv.put(mx, y, c(frame[2]))
                if mullions == 1:
                    cv.put(mx + 1, y, ink)
    if rose and w >= 16:
        # a small foiled roundel in the head: a ring of stone with 4 lobes of glass
        cx, cy = w // 2, max(5, sp // 2 + 1)
        r = max(3, w // 5)
        for y in range(cy - r - 1, cy + r + 2):
            for x in range(cx - r - 1, cx + r + 2):
                dd = math.hypot(x - cx, y - cy)
                if r - 0.6 <= dd <= r + 0.6 and cv.get(x, y)[3]:
                    cv.put(x, y, c(frame[1]))
                elif dd < r - 0.6 and cv.get(x, y)[3]:
                    lobe = abs(x - cx) <= 1 or abs(y - cy) <= 1
                    cv.put(x, y, c(frame[2]) if lobe and dd > 1 else c(glass[min(len(glass) - 1, 3)]))
    return cv


def pier(w: int, h: int, ramp: list[str], light: str = "right", shafts: int = 3, capital_at: int = -1, base_h: int = 10,
         rim: str | None = None) -> Canvas:
    """A clustered gothic pier: `shafts` round shafts side by side (each shaded as a cylinder), a capital band, a stepped base."""
    cv = Canvas(w, h)
    n = len(ramp)
    sw = w / shafts
    for x in range(w):
        k = int(x // sw)
        u = (x - k * sw) / sw  # 0..1 across this shaft
        # cylinder shading: light from one side
        lam = (u if light == "right" else 1.0 - u)
        v = 0.15 + 0.75 * (lam ** 1.6)
        if u < 0.08 or u > 0.92:
            v = 0.0  # the dark groove between shafts
        for y in range(h):
            col = ramp_at(ramp[:-1] if rim else ramp, v, x, y)
            cv.put(x, y, col)
    if rim:
        rx = w - 1 if light == "right" else 0
        for y in range(h):
            cv.put(rx, y, c(rim))
    # capital band
    cy = capital_at if capital_at >= 0 else None
    if cy is not None:
        for y in range(cy, cy + 6):
            for x in range(-2, w + 2):
                pass
    # stepped base: two plinths a bit wider are drawn by the caller (they stick out); here the base course
    for y in range(h - base_h, h):
        for x in range(w):
            v = 0.55 if (y - (h - base_h)) < 2 else 0.3
            cv.put(x, y, ramp_at(ramp, v * (0.6 + 0.4 * (x / w if light == "right" else 1 - x / w)), x, y))
    for x in range(w):
        cv.put(x, h - base_h, c(ramp[min(n - 1, 3)]))
    return cv


def capital(w: int, ramp: list[str]) -> Canvas:
    """A capital block: a flared band with a row of leaf knobs, an abacus on top."""
    h = 9
    cv = Canvas(w, h)
    for y in range(h):
        inset = max(0, 3 - y) if y < 4 else 0
        for x in range(inset, w - inset):
            if y <= 1:
                col = c(ramp[3]) if y == 0 else c(ramp[2])
            elif y >= h - 1:
                col = c(ramp[0])
            else:
                knob = ((x // 4) % 2 == 0) and 3 <= y <= 6
                col = c(ramp[3]) if knob and (x % 4) == 1 else (c(ramp[2]) if knob else c(ramp[1]))
            cv.put(x, y, col)
    return cv


def arch_band(span: int, thick: int, ramp: list[str], seed: int = 5) -> Canvas:
    """A pointed arch's moulded band (the stone over an opening): outer ink line, voussoir joints, a lit inner roll."""
    sp = arch_spring(span + 2 * thick)
    W = span + 2 * thick
    H = sp + 2
    cv = Canvas(W, H)
    for y in range(H):
        ho = lancet_halfwidth(W, H, y, sp)
        hi = lancet_halfwidth(span, H, y - thick, arch_spring(span)) if y - thick >= 0 else 0.0
        for x in range(W):
            dx = abs(x + 0.5 - W / 2)
            if dx <= ho and (dx > hi or y - thick < 0):
                depth = ho - dx
                if depth < 1:
                    col = c(ramp[0])
                elif dx - hi < 1.5 and y - thick >= 0:
                    col = c(ramp[3])  # the lit inner roll
                else:
                    ang = math.atan2(H - y, x - W / 2)
                    joint = int(ang * 18 / math.pi) != int((ang + 0.02) * 18 / math.pi)
                    col = c(ramp[0]) if joint else c(ramp[2 if depth < thick / 2 else 1])
                cv.put(x, y, col)
    return cv


def balustrade(w: int, h: int, ramp: list[str], pitch: int = 7) -> Canvas:
    """A rail, a row of turned balusters, a plinth."""
    cv = Canvas(w, h)
    for x in range(w):
        cv.put(x, 0, c(ramp[3]))
        cv.put(x, 1, c(ramp[2]))
        cv.put(x, 2, c(ramp[0]))
        cv.put(x, h - 3, c(ramp[2]))
        cv.put(x, h - 2, c(ramp[1]))
        cv.put(x, h - 1, c(ramp[0]))
    for bx in range(2, w - 2, pitch):
        for y in range(3, h - 3):
            t = (y - 3) / max(1, h - 7)
            bw = 1 if 0.25 < t < 0.45 else 2
            if 0.55 < t < 0.8:
                bw = 3
            for dx in range(-bw // 2, bw - bw // 2 + 1):
                cv.put(bx + dx, y, c(ramp[2]) if dx < 0 else c(ramp[1]))
    return cv


def rose(r: int, glass: list[str], frame: list[str], spokes: int = 12, seed: int = 9) -> Canvas:
    """A rose window: an outer ring, `spokes` radial bars, an inner ring of lobes, coloured glass by ring."""
    d = 2 * r + 1
    cv = Canvas(d, d)
    rng = random.Random(seed)
    cols = [rng.randrange(len(glass)) for _ in range(spokes * 3)]
    for y in range(d):
        for x in range(d):
            dx, dy = x - r, y - r
            dd = math.hypot(dx, dy)
            if dd > r + 0.4:
                continue
            ang = (math.atan2(dy, dx) + math.pi) / (2 * math.pi)
            seg = int(ang * spokes) % spokes
            fr = ang * spokes - int(ang * spokes)
            if dd > r - 1.5:
                cv.put(x, y, c(frame[0]))
            elif dd > r - 3:
                cv.put(x, y, c(frame[2]) if dy < 0 else c(frame[1]))
            elif abs(fr - 0.5) > 0.44 and dd > r * 0.32:
                cv.put(x, y, c(frame[1]))
            elif abs(dd - r * 0.62) < 0.8 or abs(dd - r * 0.32) < 0.9:
                cv.put(x, y, c(frame[1]))
            elif dd < r * 0.18:
                cv.put(x, y, c(glass[-1]))
            else:
                ring = 0 if dd < r * 0.32 else (1 if dd < r * 0.62 else 2)
                g = glass[(cols[seg * 3 + ring] + (1 if dy < 0 else 0)) % len(glass)]
                cv.put(x, y, c(g))
    return cv


def rib_arc(w: int, h: int, thick: int, ramp: list[str]) -> Canvas:
    """A vault rib seen from below: a pointed arc `thick` px wide, lit on its underside."""
    cv = Canvas(w, h)
    sp = h
    for y in range(h):
        ho = lancet_halfwidth(w, h, y, sp)
        hi = lancet_halfwidth(w - 2 * thick, h, y - thick, sp - thick) if y >= thick else -1
        for x in range(w):
            dx = abs(x + 0.5 - w / 2)
            if dx <= ho and dx > hi:
                inner = dx - hi < 1.2 and hi >= 0
                cv.put(x, y, c(ramp[3]) if inner else (c(ramp[0]) if ho - dx < 1 else c(ramp[1])))
    return cv


def chain(h: int, ramp: list[str]) -> Canvas:
    cv = Canvas(3, h)
    for y in range(h):
        if y % 4 in (0, 1):
            cv.put(1, y, c(ramp[2]))
        else:
            cv.put(0, y, c(ramp[1]))
            cv.put(2, y, c(ramp[1]))
    return cv


def statue(h: int, ramp: list[str], seed: int = 4) -> Canvas:
    """A robed figure on a plinth, hands folded, head bowed: a soft-edged silhouette made of an ellipse stack (no face detail)."""
    w = max(12, h // 3)
    cv = Canvas(w + 4, h)
    cx = (w + 4) / 2
    plinth = max(6, h // 7)
    for y in range(h):
        t = y / h
        if y >= h - plinth:
            hw = w / 2 + 1
        elif t < 0.12:  # head (hooded)
            hw = (w * 0.22) * math.sqrt(max(0.0, 1 - ((t - 0.06) / 0.065) ** 2))
        elif t < 0.2:
            hw = w * 0.26
        else:  # robe widening to the hem
            hw = w * (0.3 + 0.2 * (t - 0.2) / 0.65)
        for x in range(w + 4):
            dx = x + 0.5 - cx
            if abs(dx) <= hw:
                lit = dx > hw * 0.35
                fold = (int(dx) % 4 == 0) and 0.3 < t < 0.85 and y < h - plinth
                col = ramp[3] if lit and not fold else (ramp[1] if fold else ramp[2])
                if abs(abs(dx) - hw) < 1:
                    col = ramp[0]
                if y == h - plinth:
                    col = ramp[3]
                cv.put(x, y, c(col))
    return cv


# ---------------- sheet ----------------
def sheet() -> None:
    pieces = [
        ("lancet 40x140", lancet(40, 140, GLASS_MID, RAMP_MID[:4], mullions=1)),
        ("lancet 24x96", lancet(24, 96, GLASS_FAR, RAMP_FAR[:4], mullions=0)),
        ("pier 30x200", pier(30, 200, RAMP_NEAR, rim="dream_05")),
        ("capital 38", capital(38, RAMP_MID)),
        ("arch 96", arch_band(96, 8, RAMP_MID)),
        ("rose r40", rose(40, GLASS_MID, RAMP_MID[:4])),
        ("rib 160x60", rib_arc(160, 60, 5, RAMP_MID)),
        ("balustrade", balustrade(120, 18, RAMP_MID)),
        ("statue 54", statue(54, RAMP_MID)),
    ]
    W = 900
    cv = Canvas(W, 360, c("night"))
    x, y, rowh = 8, 8, 0
    for name, p in pieces:
        if x + p.w > W:
            x, y = 8, y + rowh + 8
            rowh = 0
        cv.paste(p, x, y)
        x += p.w + 10
        rowh = max(rowh, p.h)
    out = ROOT / "proofs/r18/c/kit_sheet.png"
    cv.save(out)
    cv.im.resize((W * 2, 720), Image.NEAREST).save(ROOT / "proofs/r18/c/kit_sheet_2x.png")
    print("wrote", out)


if __name__ == "__main__":
    sheet()


# ---------------- PixelLab pieces (text-only generations, art/kit/src/) recoloured to a depth ----------------
SRC = ROOT / "art/kit/src"


def _lum(p) -> float:
    return (0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]) / 255.0


def _hue_family(p) -> str:
    r, g, b = int(p[0]), int(p[1]), int(p[2])
    mx, mn = max(r, g, b), min(r, g, b)
    if mx - mn < 28:
        return "grey"
    if r >= b and r > g + 20:
        return "warm" if g > b + 10 else "red"
    if b > r + 15:
        return "blue"
    return "violet"


# pieces PixelLab drew standing on a mirror: the rows from the flat waterline down are cut (a reflection under a sky cloud read as a
# floating slab with a straight underside)
WATERLINE = {"pl_cloud_storm": 96}


def load_piece(name: str, keep_largest: bool = False, min_part: int = 0) -> Image.Image:
    im = Image.open(SRC / (name + ".png")).convert("RGBA")
    if name in WATERLINE:
        im = im.crop((0, 0, im.width, WATERLINE[name]))
    return load_piece_img(im, keep_largest, min_part)


def load_piece_img(im: Image.Image, keep_largest: bool = False, min_part: int = 0) -> Image.Image:
    a = im.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    im.putalpha(a)
    if keep_largest or min_part:
        import numpy as np
        import cv2
        arr = np.asarray(im).copy()
        op = (arr[..., 3] > 0).astype(np.uint8)
        n, lab, st, _ = cv2.connectedComponentsWithStats(op, connectivity=8)
        if n > 1:
            keep = np.zeros(n, bool)
            if keep_largest:
                keep[1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))] = True
            if min_part:
                keep[1:] |= st[1:, cv2.CC_STAT_AREA] >= min_part
            arr[..., 3] = np.where(keep[lab], arr[..., 3], 0)
            im = Image.fromarray(arr)
    return im


def recolour(im: Image.Image, ramp: list[str], glass: dict | None = None, lo: float = 0.02, hi: float = 0.98, gamma: float = 1.0,
             lift: float = 0.0, keep_warm: list[str] | None = None) -> Image.Image:
    """Value-map a piece onto a depth ramp: its luminance, stretched between its own lo/hi percentiles, picks a ramp step (posterised, no
    dither: clean edges). Saturated pixels (stained glass) map onto `glass[family]` ramps instead, keeping blue / violet / red apart but
    dark. `keep_warm` maps warm flame pixels to a small warm ramp (candles), else they go to the stone ramp."""
    import numpy as np
    arr = np.asarray(im.convert("RGBA")).copy()
    op = arr[..., 3] > 0
    if not op.any():
        return im
    L = (0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]) / 255.0
    vals = L[op]
    a, b = np.quantile(vals, lo), np.quantile(vals, hi)
    t = np.clip((L - a) / max(1e-6, b - a), 0, 1) ** gamma
    t = np.clip(t + lift, 0, 1)
    out = np.zeros_like(arr)
    rc = np.array([c(n)[:3] for n in ramp])
    idx = np.minimum((t * len(ramp)).astype(int), len(ramp) - 1)
    out[..., :3] = rc[idx]
    if glass or keep_warm:
        H, W = L.shape
        for y in range(H):
            for x in range(W):
                if not op[y, x]:
                    continue
                fam = _hue_family(arr[y, x])
                if keep_warm and fam == "warm" and L[y, x] > 0.45:
                    r2 = keep_warm
                    out[y, x, :3] = c(r2[min(len(r2) - 1, int(t[y, x] * len(r2)))])[:3]
                elif glass and fam in glass:
                    r2 = glass[fam]
                    out[y, x, :3] = c(r2[min(len(r2) - 1, int(t[y, x] * len(r2)))])[:3]
    out[..., 3] = np.where(op, 255, 0)
    return Image.fromarray(out.astype("uint8"))


def clear_region(im: Image.Image, seeds: list[tuple[int, int]], tol: float = 0.10) -> Image.Image:
    """Flood-fill from each seed over pixels whose luminance is within `tol` of the seed's and clear them (an arch's painted dark
    interior becomes see-through)."""
    im = im.copy()
    px = im.load()
    W, H = im.size
    for sx, sy in seeds:
        if not px[sx, sy][3]:
            continue
        l0 = _lum(px[sx, sy])
        stack = [(sx, sy)]
        seen = set()
        while stack:
            x, y = stack.pop()
            if (x, y) in seen or not (0 <= x < W and 0 <= y < H):
                continue
            seen.add((x, y))
            p = px[x, y]
            if not p[3] or abs(_lum(p) - l0) > tol:
                continue
            px[x, y] = (0, 0, 0, 0)
            stack.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    return im


def flip(im: Image.Image) -> Image.Image:
    return im.transpose(Image.FLIP_LEFT_RIGHT)


def record(layer_path: Path, script: str, pieces: list[str]) -> None:
    """Provenance: art/kit/provenance.json lists every shipped layer with the script that composed it and the kit pieces it used
    (tools/r18/art_checks.py provenance fails a layer with no entry)."""
    import json
    pf = ROOT / "art/kit/provenance.json"
    prov = json.loads(pf.read_text(encoding="utf-8")) if pf.exists() else {}
    prov[layer_path.relative_to(ROOT).as_posix()] = {"script": script, "pieces": pieces, "mockup": None}
    pf.write_text(json.dumps(prov, indent=1, sort_keys=True), encoding="utf-8")


# ---------------- palette snap (keeps a piece's own colour, in the game's palette) ----------------
FORBID = {"danger_red", "ferrum_3", "ferrum_4", "ichor_3", "ichor_4", "white", "sagitta_2", "sagitta_3", "sagitta_4", "enemy_2", "enemy_3",
          "enemy_4", "golem_gold", "ink_blue", "arcanum_4", "steel", "umbra_4", "yard_12", "yard_13", "dream_12", "gate_12", "belltower_14",
          "hollow_13", "skin_light", "desire_ivory"}
_PAL = None


def palette_cols() -> list:
    global _PAL
    if _PAL is None:
        import json
        p = json.load(open(ROOT / "art/palette.json", encoding="utf-8"))
        cols = []
        for e in p["master"] + p["extended"]:
            if e["name"] not in FORBID:
                h = e["hex"].lstrip("#")
                cols.append((int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)))
        _PAL = cols
    return _PAL


CLOUD_FAMILIES = ("dream_", "belltower_", "yard_0", "gate_0", "night", "dusk", "cloth_mid", "lavender", "ink", "arcanum_1", "arcanum_2")
_PAL_ONLY: dict = {}


def palette_only(prefixes: tuple) -> list:
    """The allowed palette restricted to names starting with one of `prefixes` (clouds: violet / indigo / steel only, never teal)."""
    if prefixes not in _PAL_ONLY:
        import json
        p = json.load(open(ROOT / "art/palette.json", encoding="utf-8"))
        cols = []
        for e in p["master"] + p["extended"]:
            if e["name"] not in FORBID and any(e["name"].startswith(x) for x in prefixes):
                h = e["hex"].lstrip("#")
                cols.append((int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)))
        _PAL_ONLY[prefixes] = cols
    return _PAL_ONLY[prefixes]


def snap(im: Image.Image, gain: float = 1.0, gamma: float = 1.0, warm: float = 0.0, cap: float = 1.0, only: tuple | None = None) -> Image.Image:
    """Each pixel to the nearest allowed palette colour after a value lift (gain, gamma) and an optional warm shift; `cap` caps the value
    (a far layer never gets lighter than cap of white). Keeps the piece's own hues: warm lit stone stays warm, violet shadow stays violet."""
    import numpy as np
    a = np.asarray(im.convert("RGBA")).astype(np.float32)
    rgb = a[..., :3] / 255.0
    rgb = np.clip(rgb * gain, 0, 1) ** gamma
    if warm:
        rgb[..., 0] = np.clip(rgb[..., 0] * (1 + warm), 0, 1)
        rgb[..., 2] = np.clip(rgb[..., 2] * (1 - warm * 0.5), 0, 1)
    rgb = np.minimum(rgb, cap)
    pal = np.array(palette_only(only) if only else palette_cols(), np.float32) / 255.0
    flat = rgb.reshape(-1, 3)
    # weighted distance (luma matters most)
    w = np.array([0.35, 0.45, 0.2], np.float32)
    best = np.zeros(len(flat), np.int32)
    bd = np.full(len(flat), 1e9, np.float32)
    for i, pc in enumerate(pal):
        d = (((flat - pc) ** 2) * w).sum(1)
        m = d < bd
        bd = np.where(m, d, bd)
        best = np.where(m, i, best)
    out = (pal[best] * 255).round().astype(np.uint8).reshape(rgb.shape)
    res = np.dstack([out, np.where(a[..., 3] >= 128, 255, 0).astype(np.uint8)])
    return Image.fromarray(res, "RGBA")


def drop_small(cv: "Canvas", min_area: int = 400) -> None:
    """Clear every detached piece under `min_area` px (a lone bit reads as a floating chunk; the coverage check fails them)."""
    import numpy as np
    import cv2
    a = np.asarray(cv.im).copy()
    op = (a[..., 3] > 0).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(op, connectivity=8)
    small = np.zeros(n, bool)
    small[1:] = st[1:, cv2.CC_STAT_AREA] < min_area
    a[small[lab]] = 0
    cv.im = Image.fromarray(a)
    cv.px = cv.im.load()


def cool_band(cv: "Canvas", y0: int, y1: int, k: float = 0.85) -> None:
    """The band behind the fighters a touch cooler (blue, not warm brown) and a step quieter: his warm-grey coat and Desire's ivory read
    against blue-violet stone. Re-snapped to the palette."""
    import numpy as np
    a = np.asarray(cv.im).copy()
    sub = a[y0:y1].astype(np.float32)
    rgb = sub[..., :3] * k
    rgb[..., 0] *= 0.72
    rgb[..., 2] = np.minimum(255, rgb[..., 2] * 1.18)
    sub[..., :3] = rgb
    im = snap(Image.fromarray(sub.clip(0, 255).astype(np.uint8), "RGBA"))
    a[y0:y1] = np.asarray(im)
    cv.im = Image.fromarray(a)
    cv.px = cv.im.load()


def darken_band(cv: "Canvas", y0: int, y1: int, k: float) -> None:
    """Multiply the opaque pixels in rows y0..y1 by k and snap them back to the palette (the band behind the fighters stays below them)."""
    import numpy as np
    a = np.asarray(cv.im).copy()
    sub = Image.fromarray(a[y0:y1])
    sub = snap(sub, gain=k)
    a[y0:y1] = np.asarray(sub)
    cv.im = Image.fromarray(a)
    cv.px = cv.im.load()


def ragged_bottom(im: Image.Image, depth: int = 14, seed: int = 3) -> Image.Image:
    """A cloud piece cut flat at the bottom gets a torn underside: each column loses a smooth random 2..depth px from its lowest opaque
    pixels, and the new bottom row goes a step darker (the belly in shadow)."""
    import math
    import random as _r
    im = im.copy()
    px = im.load()
    W, H = im.size
    rng = _r.Random(seed)
    ph = [rng.random() * 6.28 for _ in range(3)]
    for x in range(W):
        cut = int(2 + (depth - 2) * (0.5 + 0.3 * math.sin(x / 11.0 + ph[0]) + 0.2 * math.sin(x / 4.0 + ph[1])))
        ys = [y for y in range(H) if px[x, y][3]]
        if not ys:
            continue
        bot = max(ys)
        for y in range(bot - cut + 1, bot + 1):
            px[x, y] = (0, 0, 0, 0)
    return im


def key_flat(im: Image.Image, tol: int = 10) -> Image.Image:
    """A PixelLab image over 200x200 comes on a flat background colour: flood-fill it to clear from every border pixel of that colour."""
    im = im.convert("RGBA").copy()
    px = im.load()
    W, H = im.size
    bg = px[0, 0]
    def close(p) -> bool:
        return abs(p[0] - bg[0]) + abs(p[1] - bg[1]) + abs(p[2] - bg[2]) <= tol
    stack = [(x, 0) for x in range(W)] + [(x, H - 1) for x in range(W)] + [(0, y) for y in range(H)] + [(W - 1, y) for y in range(H)]
    seen = set()
    while stack:
        x, y = stack.pop()
        if (x, y) in seen or not (0 <= x < W and 0 <= y < H):
            continue
        seen.add((x, y))
        p = px[x, y]
        if p[3] == 0 or close(p):
            px[x, y] = (0, 0, 0, 0)
            stack.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    return im


def calm_band(cv: "Canvas", y0: int, y1: int, dark: float = 0.6, desat: float = 0.75, fade: int = 16) -> None:
    """The fighters' band (the lead: rich above and at the edges, CALM where they fight): rows y0..y1 lose most of their saturation and
    contrast toward one cool dark violet-blue (value x dark), fading in over `fade` rows at the top; re-snapped to the palette."""
    import numpy as np
    a = np.asarray(cv.im).copy().astype(np.float32)
    H = a.shape[0]
    y0c, y1c = max(0, y0), min(H, y1)
    sub = a[y0c:y1c]
    rgb = sub[..., :3] / 255.0
    L = (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2])[..., None]
    L = 0.5 * L + 0.5 * L.mean()  # flatten the contrast too
    cool = np.concatenate([L * 0.78, L * 0.8, L * 1.15], axis=-1) * dark
    ramp = np.clip((np.arange(y0c, y1c) - y0) / max(1, fade), 0, 1)[:, None, None]
    k = desat * ramp
    out = rgb * (1 - k) + cool * k
    out = out * (1 - (1 - dark) * ramp)
    sub[..., :3] = np.clip(out * 255, 0, 255)
    a[y0c:y1c] = sub
    im = snap(Image.fromarray(a.astype(np.uint8), "RGBA"))
    cv.im = im
    cv.px = cv.im.load()


def round_ends(im: Image.Image, seed: int = 5) -> Image.Image:
    """A cloud piece cut flat at its left or right side gets rounded, torn ends: an elliptical mask over its opaque box with a noisy rim."""
    import math
    import random as _r
    im = im.copy()
    px = im.load()
    bb = im.getchannel("A").getbbox()
    if bb is None:
        return im
    x0, y0, x1, y1 = bb
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    rx, ry = (x1 - x0) / 2, (y1 - y0) / 2 + 6
    rng = _r.Random(seed)
    ph = rng.random() * 6.28
    for y in range(y0, y1):
        for x in range(x0, x1):
            if not px[x, y][3]:
                continue
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 * 0.35
            wob = 0.06 * math.sin(y / 3.0 + ph) + 0.05 * math.sin(x / 5.0)
            if d > 0.92 + wob:
                px[x, y] = (0, 0, 0, 0)
    return im
