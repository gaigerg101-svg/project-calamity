#!/usr/bin/env python3
"""Run 17 lane C: the Hall's (`chamber`) arena layers at every stage, from GG's mock-ups (docs/design/BG_PIPELINE.md, method 1).

  far       s0  mock-up 02 (the calm moonlit nave, galleries, chandeliers, rose window, the chair on its steps)
            s2  mock-up 03 (the rose window burst open to the storm, chandeliers down, paper, the gallery fallen into a ramp)
            s1 and s3 fall back to s0 and s2 (the colour script dims s1; s3 is the won hall)
  mid_near  s0  four near columns, hand-built dark silhouettes with a moonlit left rim (02's foreground piers)
            s1  the same with faint Ichor cracks; s2 bright cracks (02 faint, 03 bright orange), never brighter than umbra_3
  fg        s0  the near arcade railing along the bottom (02's foreground) and vault ribs along the top, near-black

    python tools/r17c/hall_art.py
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bg_convert as bc  # noqa: E402
from hall_pieces import C, rgb  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MOCK = Path("C:/Users/gaige/calamity-demo-3/docs/art_ref/finale_mockups")
OUT = ROOT / "art/arenas/chamber"
FAR = (768, 400)
MIDN = (1024, 504)
FG = (1408, 672)
FLOOR = 60  # the floor line is this many px over every plate's bottom


def save(img: Image.Image, stage: int, layer: str) -> None:
    d = OUT / f"s{stage}"
    d.mkdir(parents=True, exist_ok=True)
    img.save(d / f"{layer}.png")
    print(d / f"{layer}.png", img.size)


def squeeze_band(img: Image.Image, top_frac: float, k: float, flat: float = 0.55) -> Image.Image:
    """The band the fighters stand in (the lead, bake-off note 1): darker (`k` x its value) and lower in contrast (each pixel `flat` of the
    way to a blurred copy), ramped in over 48 px, so the busy detail stays up high and the hero's rim wins."""
    out = img.copy()
    blur = img.filter(ImageFilter.GaussianBlur(3))
    p = out.load()
    q = blur.load()
    w, h = out.size
    y0 = int(h * top_frac)
    for y in range(y0, h):
        t = min(1.0, (y - y0) / 48.0)
        f = 1.0 - (1.0 - k) * t
        m = flat * t
        for x in range(w):
            r, g, b, a = p[x, y]
            br, bg, bb, _ = q[x, y]
            p[x, y] = (int((r + (br - r) * m) * f), int((g + (bg - g) * m) * f), int((b + (bb - b) * m) * f), a)
    return out


def lift_top(img: Image.Image, frac: float, k: float) -> Image.Image:
    """Brighten the rows above `frac` of the height by up to `k`, fading to 1.0 at `frac` (the vault and the windows: 15's light)."""
    out = img.copy()
    p = out.load()
    y1 = int(img.height * frac)
    for y in range(y1):
        f = 1.0 + (k - 1.0) * min(1.0, (y1 - y) / 60.0)
        for x in range(out.width):
            r, g, b, a = p[x, y]
            p[x, y] = (min(255, int(r * f)), min(255, int(g * f)), min(255, int(b * f)), a)
    return out


def mood(img: Image.Image) -> Image.Image:
    """From 02's cold blue toward 15's lavender (the lead, note 2): a little more red, less green."""
    out = img.copy()
    p = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = p[x, y]
            p[x, y] = (min(255, int(r * 1.12 + 6)), int(g * 0.9), min(255, int(b * 0.98)), a)
    return out


ROSE = ["#443060", "#5b3d6e", "#774a78"]  ## the glass: yard_04..06, rose-magenta a step under danger (the lead: "a flat pink disc")
TRACERY = ["#13121c", "#1d1b29", "#292636"]  ## the stone tracery: near-black, so the window reads as glass in a dark frame (02, 15)


def rose_window(img: Image.Image, cx: int, cy: int, r: int) -> None:
    """15's rose window, darker (the lead's note 2): inside the circle the bright pixels are glass (on the rose ramp by value), the darker
    ones are tracery (near-black stone). The split is the circle's own median value, so about half reads as frame."""
    p = img.load()
    pts = []
    for y in range(max(0, cy - r), min(img.height, cy + r + 1)):
        for x in range(max(0, cx - r), min(img.width, cx + r + 1)):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r and p[x, y][3]:
                pts.append((x, y, bc.luma(p[x, y][:3])))
    if not pts:
        return
    ls = sorted(v for (_, _, v) in pts)
    med = ls[len(ls) // 2]
    hi = ls[int(len(ls) * 0.95)]
    glass = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in ROSE]
    stone = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in TRACERY]
    for (x, y, v) in pts:
        if v >= med:
            t = (v - med) / max(1.0, hi - med)
            c = glass[max(0, min(len(glass) - 1, int(t * len(glass))))]
        else:
            t = v / max(1.0, med)
            c = stone[max(0, min(len(stone) - 1, int(t * len(stone))))]
        p[x, y] = (c[0], c[1], c[2], 255)
    # the rim: a 2 px ring of dark stone round the window
    for y in range(max(0, cy - r - 2), min(img.height, cy + r + 3)):
        for x in range(max(0, cx - r - 2), min(img.width, cx + r + 3)):
            d2 = (x - cx) ** 2 + (y - cy) ** 2
            if r * r < d2 <= (r + 2) ** 2:
                p[x, y] = stone[1] + (255,)


def recede(img: Image.Image, boxes: list[tuple[int, int, int, int]]) -> None:
    """Self-critique 2: the painting's own chandeliers were as big and as bright as the play layer's grapple chandeliers, so the near ones
    read as background. In these boxes every warm pixel (the brass and the amber drops) becomes cold dark stone: far chandeliers recede."""
    p = img.load()
    dark = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in ("#1d1b29", "#292636", "#383345")]
    for (x0, y0, x1, y1) in boxes:
        for y in range(max(0, y0), min(img.height, y1)):
            for x in range(max(0, x0), min(img.width, x1)):
                r, g, b, a = p[x, y]
                if a and r > b + 8:
                    c = dark[min(2, int(bc.luma((r, g, b)) / 40))]
                    p[x, y] = (c[0], c[1], c[2], 255)


def far(stage: int, file: str, crop: tuple[int, int, int, int], gain: float, window: tuple[int, int, int] | None,
        chandeliers: list[tuple[int, int, int, int]] | None = None) -> None:
    src = Image.open(MOCK / file).convert("RGBA").crop(crop)
    s = FAR[1] / src.height
    w = round(src.width * s)
    pre = mood(src.resize((w, FAR[1]), Image.BOX))
    pre = lift_top(pre, 0.5, 1.32)  # session 4 (the lead: toward 15's paler hall): more light up high
    pre = squeeze_band(pre, 0.55, 0.74)
    # self-critique 2 (next to 15): the whole plate sat under lavender, so the hall read murky, not 15's lavender; over the fighters'
    # band (the top 45%: vaults, windows, the rose window) one step lighter is allowed (to dream_06/07), the band keeps the lavender cap
    top = bc.bg_palette(170.0)
    img = bc.convert(pre, (w, FAR[1]), gain=gain, sat=0.9, dither=12, pal_top=top, split_y=int(FAR[1] * 0.45))
    img = img.crop((w - FAR[0], 0, w, FAR[1]))
    if window is not None:
        rose_window(img, *window)
    if chandeliers:
        recede(img, chandeliers)
    save(img, stage, "far")


def columns(stage: int) -> None:
    rng = random.Random(17 + stage)
    im = Image.new("RGBA", MIDN, (0, 0, 0, 0))
    p = im.load()

    def put(x: int, y: int, c: str) -> None:
        if 0 <= x < MIDN[0] and 0 <= y < MIDN[1]:
            p[x, y] = rgb(c)

    floor_y = MIDN[1] - FLOOR
    for cx in (176, 512, 848):  # self-critique 1: four flat black bars cut the painting; three, narrower, modelled
        w = 30
        x0 = cx - w // 2
        # the shaft, cold dark stone: a lit left edge, two flutes, a dark right side
        for y in range(0, floor_y + 8):
            for x in range(x0, x0 + w):
                t = x - x0
                c = "g4"
                if t == 0:
                    c = "g6"
                elif t < 3:
                    c = "g5"
                elif t in (8, 15, 22):
                    c = "g3"
                elif t > w - 5:
                    c = "g2"
                elif t > w - 11:
                    c = "g3" if (x + y) % 2 == 0 else "g4"
                put(x, y, c)
        # a capital ring 150 px down and the base on the floor
        for (yy, hh) in ((150, 10), (floor_y - 14, 22)):
            for y in range(yy, yy + hh):
                for x in range(x0 - 5, x0 + w + 5):
                    t = x - (x0 - 5)
                    c = "g4" if t > 2 else "g6"
                    if y == yy:
                        c = "lavender" if t < w // 2 else "g5"
                    elif y == yy + hh - 1 or t > w + 5:
                        c = "g2"
                    put(x, y, c)
        # Ichor cracks that grow by stage (dim amber only)
        if stage >= 1:
            n = 2 if stage == 1 else 5
            for _ in range(n):
                x = x0 + rng.randint(6, w - 10)
                y = rng.randint(170, floor_y - 30)
                for s in range(rng.randint(20, 46) * (1 if stage == 1 else 2)):
                    if y >= floor_y - 16:
                        break  # never past the column's base
                    put(x, y, "ich" if stage == 1 or s % 5 else "um2")
                    if stage >= 2:
                        put(x + 1, y, "ld")
                    y += 1
                    if rng.random() < 0.35:
                        x += rng.choice((-1, 1))
                        x = max(x0 + 3, min(x0 + w - 4, x))
    # 15's rose vines climbing the columns' edges (dark wine leaves, a few deep crimson roses: never danger crimson)
    for cx in (176, 512, 848):
        x0 = cx - 15
        for side, sx in ((0, x0 - 2), (1, x0 + 30)):
            y = 150 + side * 40
            x = sx
            while y < floor_y - 30:
                put(x, y, "f1")
                if (y + side * 3) % 7 == 0:
                    put(x - 1, y, "wine")
                    put(x + 1, y + 1, "wine")
                if (y + side * 5) % 23 == 0:
                    put(x, y - 1, "ferrum2")
                    put(x + 1, y, "ferrum2")
                    put(x, y + 1, "f1")
                y += 1
                x = sx + (1 if (y // 9) % 2 else 0)
    # 15's two robed statues on plinths, flanking the middle bay; at s2 the right one is down (ARENA_BRIEF: "a statue is down")
    for sx in (344, 680):
        down = stage >= 2 and sx == 680
        pb = floor_y + 6
        for y in range(pb - 34, pb):
            for x in range(sx - 9, sx + 9):
                t = x - (sx - 9)
                put(x, y, "lavender" if y == pb - 34 and t < 9 else ("g5" if t < 2 else ("g2" if t > 15 else "g4")))
        if down:
            # the figure lies broken at the plinth's foot: a long low hump, the head apart
            for x in range(sx + 10, sx + 50):
                hgt = 7 - abs(x - (sx + 28)) // 6
                for y in range(pb - hgt, pb):
                    put(x, y, "g5" if y == pb - hgt else "g3")
            for y in range(pb - 6, pb):
                for x in range(sx + 54, sx + 60):
                    put(x, y, "g4" if x > sx + 55 else "g5")
            continue
        top = pb - 34 - 54
        for y in range(top, pb - 34):
            k = y - top
            if k < 8:
                half = [2, 3, 3, 4, 4, 4, 3, 3][k]  # the hooded head
            elif k < 10:
                half = 3
            elif k < 14:
                half = 6 + (k - 10) // 2  # the shoulders
            else:
                half = min(10, 7 + (k - 14) // 12)  # the robe, flaring to the plinth
            for x in range(sx - half, sx + half + 1):
                d = x - sx
                c = "g4"
                if d <= -half + 1:
                    c = "g6" if k > 2 else "g5"
                elif d >= half - 1:
                    c = "g2"
                elif k < 8 and d > -1:
                    c = "g2"  # the face in the hood's shadow
                elif 20 <= k <= 23 and abs(d) < 5:
                    c = "g5" if k == 20 else "g3"  # the clasped hands
                elif k > 24 and d in (-4, 1, 5):
                    c = "g3"  # the robe's folds
                put(x, y, c)
    save(im, stage, "mid_near")


def fg() -> None:
    im = Image.new("RGBA", FG, (0, 0, 0, 0))
    p = im.load()

    def put(x: int, y: int, c: str) -> None:
        if 0 <= x < FG[0] and 0 <= y < FG[1]:
            p[x, y] = rgb(c)

    h = FG[1]
    # the near arcade railing (02's foreground): a rail, posts every 88 px, pointed arches between, all near-black
    rail_top = h - 30
    for x in range(FG[0]):
        for y in range(rail_top, rail_top + 4):
            put(x, y, "night" if y > rail_top else "dusk")
        for y in range(rail_top + 4, h):
            px = x % 88
            if px < 8 or y > h - 6:
                put(x, y, "ink")
            else:
                # a pointed arch opening in each bay
                ax = px - 48
                top = rail_top + 8 + abs(ax) // 3
                if y < top or abs(ax) > 30:
                    put(x, y, "ink")
        if x % 88 < 8:
            for y in range(rail_top - 8, rail_top):
                put(x, y, "night" if x % 88 > 0 else "dusk")
    # vault ribs along the top: shallow pointed arches between the bays, near-black, the bottom edge lit one step
    for x in range(FG[0]):
        bx = x % 176 - 88
        depth = 26 - (abs(bx) * abs(bx)) // 330
        depth = max(6, depth)
        for y in range(0, depth):
            put(x, y, "ink")
        put(x, depth, "night")
    save(im, 0, "fg")


def main() -> None:
    far(0, "02_phase1_hall_100.png", (0, 0, 1335, 620), 0.82, (675, 97, 66), [(70, 100, 150, 175), (275, 100, 355, 175), (465, 100, 545, 175)])
    far(2, "03_phase1_hall_33.png", (0, 0, 1335, 610), 0.88, None, [(285, 60, 395, 150)])
    for s in (0, 1, 2):
        columns(s)
    fg()


if __name__ == "__main__":
    main()
