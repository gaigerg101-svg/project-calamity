"""Run 61 D (NEXT 9, the lead's window to 15:15, for B): the final boss's danger marks as DRAWN shapes, art/bosses/r59/marks/*.png, at B's rects
(the opaque pixels touch all four edges: bbox == the rect, the hit area unchanged; alpha 0/255; only R59ArtMarks' ramp INK 12081a / RED_LO 5a1e2e /
RED_MID c02a5a / RED_HOT ff4f88, never gold; live denser and hotter than warn; two frames each, alternating every 4 ticks).
  sweep  110 x 32 (facing right: he stands at the left edge; the crook's arc runs right; the bottom row is the floor): drawn in context by PixelLab
         (inpaint on the Cairnspire hall, mirrored so he faces right), snapped to the ramp; warn = the same arc cooled and thinned.
  ring_warn 48 x 6 (the hall sweep's warn at his feet, symmetric): a floor line with rune spikes.
  wave_live 24 x 20 (the hall sweep's moving front, leading edge right): a tongue of crimson fire.
python tools/r61d/marks61.py --sweep=<candidate png (256 x 128, the box at 140,64)>"""
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/bosses/r59/marks"
INK, LO, MID, HOT = (0x12, 0x08, 0x1a), (0x5a, 0x1e, 0x2e), (0xc0, 0x2a, 0x5a), (0xff, 0x4f, 0x88)
RAMP = [INK, LO, MID, HOT]


def near(c):
    return min(RAMP, key=lambda r: sum((int(c[i]) - r[i]) ** 2 for i in range(3)))


def snap(im: Image.Image) -> Image.Image:
    o = Image.new("RGBA", im.size, (0, 0, 0, 0))
    for y in range(im.height):
        for x in range(im.width):
            p = im.getpixel((x, y))
            if p[3] >= 128:
                o.putpixel((x, y), near(p) + (255,))
    return o


def despeckle(im: Image.Image) -> Image.Image:
    """PixelLab's loose sparkle pixels (no opaque 4-neighbour) out: a mark reads as one shape, and loose dots in a row read as a dotted line."""
    o = im.copy()
    w, h = o.size
    for y in range(h):
        for x in range(w):
            if im.getpixel((x, y))[3] and not any(0 <= x + dx < w and 0 <= y + dy < h and im.getpixel((x + dx, y + dy))[3] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                o.putpixel((x, y), (0, 0, 0, 0))
    return o


def fill_edges(im: Image.Image, floor: bool = True) -> Image.Image:
    """bbox == the rect: the bottom row is the floor line (solid, MID with an INK under-stroke where the art left it empty), the top row keeps
    at least the arc's crest; the left / right columns are touched by the floor line."""
    w, h = im.size
    if floor:
        for x in range(w):
            if im.getpixel((x, h - 1))[3] == 0:
                im.putpixel((x, h - 1), MID + (255,))
    if not any(im.getpixel((x, 0))[3] for x in range(w)):  # the crest must touch the top: lift the highest column's pixel
        best = None
        for y in range(h):
            xs = [x for x in range(w) if im.getpixel((x, y))[3]]
            if xs:
                best = (xs[len(xs) // 2], y)
                break
        if best is not None:
            for y in range(0, best[1]):
                im.putpixel((best[0], y), HOT + (255,))
    return im


def cool(im: Image.Image, frame: int) -> Image.Image:
    """warn = the same shape cooler and thinner: HOT -> MID, MID -> LO, and an ordered dither drops LO interior pixels (never on a row edge)."""
    o = im.copy()
    w, h = o.size
    for y in range(h):
        for x in range(w):
            p = o.getpixel((x, y))
            if p[3] == 0:
                continue
            c = p[:3]
            if c == HOT:
                o.putpixel((x, y), MID + (255,))
            elif c == MID and y != h - 1:
                o.putpixel((x, y), LO + (255,))
            elif c == LO and y != h - 1 and ((x + y + frame) % 3 == 0):
                o.putpixel((x, y), INK + (255,))
    return o


def shimmer(im: Image.Image, frame: int) -> Image.Image:
    """frame 1 of a live mark: the hot crest moves one step along the arc (MID <-> HOT swap on every 4th column, shifted by the frame)."""
    o = im.copy()
    w, h = o.size
    for y in range(h - 1):
        for x in range(w):
            p = o.getpixel((x, y))
            if p[3] and (x + frame * 2) % 4 == 0:
                if p[:3] == MID:
                    o.putpixel((x, y), HOT + (255,))
                elif p[:3] == HOT:
                    o.putpixel((x, y), MID + (255,))
    return o


def ring_warn(frame: int) -> Image.Image:
    w, h = 48, 6
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for x in range(w):
        im.putpixel((x, h - 1), MID + (255,))
        im.putpixel((x, h - 2), INK + (255,))
    for i, x in enumerate(range(2, w - 1, 5)):  # rune spikes, alternate tall / short, the tall ones swap each frame
        tall = (i + frame) % 2 == 0
        top = 0 if tall else 2
        for y in range(top, h - 2):
            im.putpixel((x, y), (HOT if y == top else LO) + (255,))
        im.putpixel((x - 1, h - 3), LO + (255,))
        im.putpixel((x + 1, h - 3), LO + (255,))
    im.putpixel((w - 1, 0), LO + (255,))  # the edges touched
    im.putpixel((0, 0), LO + (255,))
    return im


def wave_live(frame: int) -> Image.Image:
    w, h = 24, 20
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    import math
    for x in range(w):
        t = x / (w - 1)
        top = int(round((h - 1) * (1.0 - math.sin(t * math.pi * 0.95) ** 1.2))) if t < 0.92 else 2 + int((t - 0.92) * 40)
        top = max(0, min(h - 1, top))
        for y in range(top, h):
            d = y - top
            c = INK if d == 0 else (HOT if d <= 2 + ((x + frame) % 2) else (MID if (x + y + frame) % 3 else LO))
            if y == h - 1:
                c = MID
            im.putpixel((x, y), c + (255,))
    for y in range(h):  # the leading edge (right): an ink rim with a hot line inside it
        if im.getpixel((w - 1, y))[3]:
            im.putpixel((w - 1, y), INK + (255,))
    im.putpixel((w - 1, h - 1), MID + (255,))
    return im


def column(live: bool, frame: int) -> Image.Image:
    """ichor_rain's falling column, 24 x 280, symmetric. warn: its two edges (INK + MID, 2 px) the full height, a seal at the lid and on the floor
    (a box with a hot cross), a sparse ordered dither of LO between that crawls down one row each frame; live: the column itself, a MID body with a
    HOT core band and INK edges, the core's bright notches moving down each frame."""
    w, h = 24, 280
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y in range(h):
        for x in (0, w - 1):
            im.putpixel((x, y), INK + (255,))
        for x in (1, w - 2):
            im.putpixel((x, y), (HOT if live else MID) + (255,))
        for x in range(2, w - 2):
            if live:
                core = abs(x - (w - 1) / 2.0) < 3.5
                c = HOT if core and (y + frame * 3) % 9 < 6 else (MID if core or (x + y + frame) % 4 else LO)
                im.putpixel((x, y), c + (255,))
            elif (x * 3 + y + frame) % 6 == 0:
                im.putpixel((x, y), LO + (255,))
    for y0 in (0, h - 10):  # the two seals
        for y in range(y0, y0 + 10):
            for x in range(w):
                edge = y in (y0, y0 + 9) or x in (0, w - 1)
                cross = x in (w // 2 - 1, w // 2) or y in (y0 + 4, y0 + 5)
                im.putpixel((x, y), (INK if edge else (HOT if cross else MID)) + (255,))
    return im


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    cand = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--sweep=")), "")
    if cand:
        src = Image.open(cand).convert("RGBA").crop((140, 64, 250, 96))
        live = fill_edges(despeckle(snap(src)))
        live.save(OUT / "sweep_live_0.png")
        fill_edges(shimmer(live, 1)).save(OUT / "sweep_live_1.png")
        fill_edges(cool(live, 0)).save(OUT / "sweep_warn_0.png")
        fill_edges(cool(live, 1)).save(OUT / "sweep_warn_1.png")
    for f in (0, 1):
        column(False, f).save(OUT / f"column_warn_{f}.png")
        column(True, f).save(OUT / f"column_live_{f}.png")
        ring_warn(f).save(OUT / f"ring_warn_{f}.png")
        wave_live(f).save(OUT / f"wave_live_{f}.png")
    for p in sorted(OUT.glob("*.png")):
        im = Image.open(p).convert("RGBA")
        bb = im.getchannel("A").getbbox()
        cols = {im.getpixel((x, y))[:3] for y in range(im.height) for x in range(im.width) if im.getpixel((x, y))[3]}
        print(p.name, im.size, "bbox", bb, "full" if bb == (0, 0, im.width, im.height) else "NOT FULL", "colours", len(cols), "ok" if cols <= set(RAMP) else "OFF RAMP")


if __name__ == "__main__":
    main()
