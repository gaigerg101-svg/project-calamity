"""Run 61 D (N21, for B): the den's (arena49) east wall broken open at floor level, three stages, as OVERLAYS (only the changed pixels):
art/arenas/snow/boss49/r61/wall_break_1..3.png, 72 x 128, placed with the bottom-right at arena (1920, 1000) (flip_h for the west wall at (0, 1000)).
Drawn in context: proofs/r61/d/gen/den_east_ctx.png (mid.png at x 1792-1920, y 840-1032 + the Kit49 wall strip x 1888-1920 in its own stone colours).
The hole: the strip's lower 96 px (arena y 904-1000), outside = dark night blue into an opal-white snow light (never gold); rubble <= 2 px tall on the walk line.
python tools/r61d/den_wall61.py [--polished=<png of stage 3 from PixelLab edit_image>]"""
import random
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CTX = ROOT / "proofs/r61/d/gen/den_east_ctx.png"
OUT = ROOT / "art/arenas/snow/boss49/r61"
LOOK = ROOT / "proofs/r61/d/look"
OX, OY = 56, 32  # the overlay's top-left in the context canvas (arena 1848, 872)
W, H = 72, 128
SX = 96  # the wall strip's inner face in the canvas (arena 1888)
FLOOR = 160  # the walk line in the canvas (arena 1000)
NIGHT = (0x1a, 0x24, 0x44)
NIGHT2 = (0x24, 0x34, 0x5c)
GLOW1 = (0x5e, 0x7c, 0xa8)
GLOW2 = (0x9c, 0xb8, 0xd8)
OPAL = (0xd8, 0xe6, 0xf4)
FROST = (0xb8, 0xd0, 0xe8)
INK = (0x06, 0x07, 0x12)
STONE = [(0x14, 0x19, 0x2b), (0x1b, 0x22, 0x38), (0x0e, 0x12, 0x25), (0x27, 0x30, 0x4a)]


def put(im, x, y, c):
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), c + (255,))


def hole(im, top_rng, rnd, open_frac=1.0):
    """The opening in the strip: x SX..128, from a jagged top (top_rng) down to the floor; open_frac < 1 = only the lower part is open."""
    tops = {}
    for x in range(SX - 2, 128):
        t = rnd.randint(*top_rng)
        if x < SX + 2:
            t += 6
        tops[x] = int(FLOOR - (FLOOR - t) * open_frac)
    for x, t in tops.items():
        for y in range(t, FLOOR):
            f = (y - t) / max(1, FLOOR - t)
            cx = abs(x - 112) / 16.0
            g = f * (1.0 - 0.5 * cx)
            c = NIGHT if g < 0.25 else NIGHT2 if g < 0.45 else GLOW1 if g < 0.65 else GLOW2 if g < 0.82 else OPAL
            put(im, x, y, c)
        put(im, x, t - 1, INK)  # the broken brick edge: ink, then a frost lip under it
        put(im, x, t, FROST if (x % 3) else GLOW2)
    for _ in range(int(9 * open_frac)):  # flakes beyond
        x = rnd.randint(SX + 2, 126)
        y = rnd.randint(min(tops.values()) + 4, FLOOR - 6)
        put(im, x, y, OPAL)
    return tops


def rubble(im, rnd, n, y_floor=FLOOR):
    for _ in range(n):
        x = rnd.randint(SX - 10, SX + 26)
        w = rnd.randint(2, 4)
        c = rnd.choice(STONE)
        for dx in range(w):
            put(im, x + dx, y_floor - 1, c)
            if dx in (1, 2):
                put(im, x + dx, y_floor - 2, STONE[3])


def crack(im, rnd, light=True):
    x = 116
    for y in range(66, FLOOR):
        x += rnd.choice([-1, 0, 0, 1]) if y % 3 == 0 else 0
        x = max(SX + 4, min(126, x))
        put(im, x - 1, y, INK)
        put(im, x, y, OPAL if light and y % 5 != 0 else GLOW1)
        put(im, x + 1, y, INK)
        if y % 17 == 0:  # a branch
            for k in range(1, 5):
                put(im, x + k, y - k, INK)


def overlay(stage_img, ctx):
    """Only what the stage CHANGED (a pixel whose colour moved > 60 in sum, plus its neighbours that moved > 20): a PixelLab edit re-renders every
    pixel a little, and the unchanged wall must stay the room's own (the real Kit49 strip and mid.png), never this canvas's approximation."""
    def dist(x, y):
        a = stage_img.getpixel((OX + x, OY + y))
        b = ctx.getpixel((OX + x, OY + y))
        return sum(abs(a[i] - b[i]) for i in range(3))
    o = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    strong = {(x, y) for y in range(H) for x in range(W) if dist(x, y) > 60}
    keep = set(strong)
    for (x, y) in strong:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                q = (x + dx, y + dy)
                if 0 <= q[0] < W and 0 <= q[1] < H and q not in keep and dist(*q) > 20:
                    keep.add(q)
    for (x, y) in keep:
        o.putpixel((x, y), stage_img.getpixel((OX + x, OY + y))[:3] + (255,))
    return o


def main():
    ctx = Image.open(CTX).convert("RGBA")
    pol = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--polished=")), "")
    rnd = random.Random(61)
    s1 = ctx.copy()
    crack(s1, rnd)
    rnd = random.Random(62)
    s2 = ctx.copy()
    crack(s2, random.Random(61), light=False)
    hole(s2, (100, 108), rnd, 0.55)
    for (x, y) in [(104, 92), (118, 78), (110, 120)]:  # chunks in the air
        for dx in range(3):
            for dy in range(3):
                put(s2, x + dx, y + dy, STONE[(dx + dy) % 3])
        put(s2, x, y, STONE[3])
    rubble(s2, rnd, 3)
    pol2 = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--polished2=")), "")
    if pol2:
        s2 = Image.open(pol2).convert("RGBA")
    rnd = random.Random(63)
    s3 = Image.open(pol).convert("RGBA") if pol else ctx.copy()
    if not pol:
        hole(s3, (62, 70), rnd)
        rubble(s3, rnd, 4)
    else:  # B: nothing on the walk line above 2 px in the opening (he walks through): rows FLOOR-9 .. FLOOR-3 take the light above them
        for x in range(SX, 128):
            src = s3.getpixel((x, FLOOR - 12))
            for y in range(FLOOR - 9, FLOOR - 2):
                s3.putpixel((x, y), src)
    for s in (s2, s3):  # the floor itself (the walk line and below) stays the room's own: nothing drawn under y FLOOR
        for y in range(FLOOR, s.height):
            for x in range(s.width):
                s.putpixel((x, y), ctx.getpixel((x, y)))
    OUT.mkdir(parents=True, exist_ok=True)
    LOOK.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGBA", (128 * 4 * 3 + 12, 192 * 3), (60, 64, 80, 255))
    for i, s in enumerate([s1, s2, s3]):
        overlay(s, ctx).save(OUT / f"wall_break_{i + 1}.png")
        s.save(ROOT / f"proofs/r61/d/gen/den_s{i + 1}_full.png")
        sheet.alpha_composite(s.resize((384, 576), Image.NEAREST), ((i + 1) * 388, 0))
    sheet.alpha_composite(ctx.resize((384, 576), Image.NEAREST), (0, 0))
    sheet.convert("RGB").save(LOOK / "den_wall_stages_3x.png")
    print("wrote", OUT)


if __name__ == "__main__":
    main()
