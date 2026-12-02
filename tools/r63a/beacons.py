"""Run 63 A (W2, WORLD > R63 BEACONS, W's code): the exit beacon, one per area, dim and lit, from one PixelLab candidate (job 8ad9a23b, pick
PICK: a stone lantern post with a glass cage), recoloured per area in code (its teal glass ramp -> the area's own light ramp; never gold).

python tools/r63a/beacons.py  ->  art/world/r63/beacon_<area>_{dim,lit}.png (24x48, standing on its bottom row, centred, alpha 0/255)
                                  proofs/r63/a/beacons_3x.png (all twelve on the six areas' backdrops at 3x)
DIM: the glass dark (the ramp's two lowest steps), no glow. LIT: the glass in the ramp's top steps with a white-hot core column, a 1 px
ordered-dither halo round the cage in the ramp's second step (alpha stays 0 / 255), two spark pixels over the roof.
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "proofs/r63/a/cands/beacon"
PICK = 2
OUT = ROOT / "art/world/r63"
W, H = 24, 48

TEAL = ["0c3f4c", "14808a", "2ed0be", "9af5dc"]
# the area's own light: four steps dark -> bright (art/palette.json names where one fits); NO gold (ffc934 / fff08a)
RAMPS: dict[str, list[str]] = {
    "home": ["6b2a10", "bf5700", "e8823a", "ffd0a0"],        # lamp-warm (umbra), the evening yard's lanterns
    "forest": ["0c3f4c", "14808a", "2ed0be", "9af5dc"],      # glowcap teal (sagitta)
    "deep": ["1c2a6a", "3a62c8", "6aa8ff", "c8e8ff"],        # deep blue-cyan
    "snow": ["2e4a7a", "6a9ae0", "b5d0ff", "f0f6ff"],        # ice white-blue
    "wasteland": ["4e1a10", "a8401a", "ff7a3a", "ffc8a0"],   # ember orange (never the danger crimson)
    "cairnspire": ["2e2273", "5b47c9", "8f80f0", "d0c8ff"],  # violet (arcanum)
}
## the lit glass's saturated step (the lead 02:50: "the lit glass a step more saturated")
GLASS: dict[str, str] = {"home": "ff9a3a", "forest": "2ee8c8", "deep": "4a9cff", "snow": "8cc0ff", "wasteland": "ff6a2a", "cairnspire": "9a7aff"}
NIGHT = "1a1526"
INK = "0b0912"
DUSK = "2e2742"
WHITE = "f8f2e0"
BACKS = {"home": ("art/arenas/tutorial58/far.png", 200, 40), "forest": ("art/arenas/forest/arena_back.png", 0, 120),
         "deep": ("art/arenas/forest/d2_play.png", 0, 200), "snow": ("art/arenas/snow/boss49/deep.png", 0, 100),
         "wasteland": ("art/arenas/wasteland57/far.png", 60, 100), "cairnspire": ("art/arenas/cairnspire_r59/far_0.png", 100, 120)}


def rgb(h: str) -> tuple[int, int, int, int]:
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def base() -> Image.Image:
    im = Image.open(SRC / f"c{PICK:02d}.png").convert("RGBA")
    a = im.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    im.putalpha(a)
    bb = im.getbbox()
    word = im.crop(bb)
    assert word.width <= W and word.height <= H, word.size
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.alpha_composite(word, ((W - word.width) // 2, H - word.height))
    return out


def glass_mask(im: Image.Image) -> list[tuple[int, int, int]]:
    """(x, y, step) of every glass pixel: its teal ramp step 0-3 (white counts as 4: the core)."""
    px = im.load()
    out = []
    tl = [rgb(t)[:3] for t in TEAL]
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] == 0:
                continue
            if c[:3] in tl:
                out.append((x, y, tl.index(c[:3])))
            elif c[:3] == rgb(WHITE)[:3]:
                out.append((x, y, 4))
    return out


def make(area: str, lit: bool) -> Image.Image:
    im = base()
    px = im.load()
    ramp = [rgb(h) for h in RAMPS[area]]
    g = glass_mask(im)
    for x, y, s in g:
        if lit:
            gl = rgb(GLASS[area])
            px[x, y] = [ramp[1], gl, gl, ramp[2], ramp[3]][s]  # the area's saturated colour carries the glass; white only in the core
        else:
            px[x, y] = [rgb(NIGHT), rgb(NIGHT), rgb(DUSK), ramp[0], ramp[0]][s]
    if lit and g:
        xs = [p[0] for p in g]
        ys = [p[1] for p in g]
        x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
        cx = (x0 + x1) // 2
        # a white-hot core: three pixels in the middle of the glass
        gs = {(p[0], p[1]) for p in g}
        my = (y0 + y1) // 2
        for y in (my - 1, my, my + 1):
            if (cx, y) in gs:
                px[cx, y] = rgb(WHITE)
        # a 1 px ordered-dither halo round the cage (only on empty pixels, checker), the ramp's second step
        halo = []
        for y in range(max(0, y0 - 6), min(H, y1 + 5)):
            for x in range(W):
                if px[x, y][3]:
                    continue
                near = any(0 <= x + dx < W and 0 <= y + dy < H and px[x + dx, y + dy][3] for dx in (-1, 0, 1) for dy in (-1, 0, 1))
                if near and (x + y) % 2 == 0 and y <= y1 + 2:
                    halo.append((x, y))
        for x, y in halo:
            px[x, y] = ramp[1]
        # two sparks over the roof
        top = min(y for y in range(H) if any(px[x, y][3] for x in range(W)))
        for sx, sy in ((cx - 2, top - 3), (cx + 2, top - 5)):
            if 0 <= sx < W and 0 <= sy < H:
                px[sx, sy] = ramp[3]
    a = im.getchannel("A")
    assert set(a.tobytes()) <= {0, 255}
    return im


BAYER4 = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
SW, SH = 24, 112


def shaft(area: str, lit: bool) -> Image.Image:
    """The beacon's light shaft rising from the cage (W's code places its bottom row on the cage's top): an ordered-dither column, dense
    at the bottom, thinning up in Bayer steps (alpha 0 / 255 only); core / inner / outer bands in the area's glass, ramp step 2, ramp step 1.
    DIM: a faint 2 px wisp in ramp step 1 that dies out by half height."""
    im = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    px = im.load()
    ramp = [rgb(h) for h in RAMPS[area]]
    cx = SW // 2
    for y in range(SH):
        up = (SH - 1 - y) / (SH - 1)  # 0 at the bottom, 1 at the top
        for x in range(SW):
            dx = abs(x - cx + 0.5)
            th = BAYER4[(y % 4) * 4 + (x % 4)] / 16.0
            if lit:
                if dx < 1.5:
                    dens, col = 1.0 - up * 0.85, (rgb(WHITE) if up < 0.12 else rgb(GLASS[area]))
                elif dx < 3.5:
                    dens, col = 0.85 - up * 0.85, rgb(GLASS[area])
                elif dx < 6.0 + up * 3.0:  # the outer band widens a little as it rises
                    dens, col = 0.45 - up * 0.45, ramp[1]
                else:
                    continue
            else:
                if dx >= 1.5:
                    continue
                dens, col = 0.4 - up * 0.8, ramp[1]
            if th < dens:
                px[x, y] = col
    return im


def ember_drum(f: int) -> Image.Image:
    """A burning oil drum, 20x32, the drum (12 wide, 14 tall, rusted iron with two ribs) on the bottom rows, fire rising out of its open top:
    three flame drawings (tips at different heights, an ember core); ink outline; ember ramp (no gold, no danger crimson)."""
    im = Image.new("RGBA", (20, 32), (0, 0, 0, 0))
    px = im.load()
    IRON = [rgb("1a1526"), rgb("3b221f"), rgb("6b4230"), rgb("9c6a42")]
    FIRE = [rgb("6b2a10"), rgb("bf5700"), rgb("e8823a"), rgb("ffb27a"), rgb("ffe8d0")]
    x0, x1, yt, yb = 4, 15, 18, 31
    for y in range(yt, yb + 1):
        for x in range(x0, x1 + 1):
            edge = x in (x0, x1) or y == yb
            if edge:
                px[x, y] = rgb(INK)
                continue
            shade = 3 if x <= x0 + 2 else (2 if x <= x1 - 3 else 1)  # lit from the left
            if y in (yt + 3, yt + 9):
                shade = max(0, shade - 1)  # the ribs
            px[x, y] = IRON[shade]
    for x in range(x0, x1 + 1):  # the rim
        px[x, yt] = rgb(INK) if x in (x0, x1) else IRON[3]
    # the flame: columns of heights per frame, hotter inside
    heights = [[5, 8, 11, 9, 13, 10, 7, 9, 6, 4], [4, 9, 10, 12, 9, 11, 9, 6, 7, 3], [6, 7, 12, 10, 11, 13, 8, 7, 5, 4]][f]
    for i, hgt in enumerate(heights):
        x = x0 + 1 + i
        for k in range(hgt):
            y = yt - 1 - k
            if y < 0:
                break
            u = k / max(1, hgt - 1)
            centre = 2 <= i <= 7
            if u > 0.8:
                col = FIRE[1]
            elif u > 0.5:
                col = FIRE[2]
            elif centre and u < 0.3:
                col = FIRE[4] if (i in (4, 5)) else FIRE[3]
            else:
                col = FIRE[3] if centre else FIRE[2]
            px[x, y] = col
    for (sx, sy) in ((7 + f, 2 + f), (12 - f, 4)):  # sparks
        px[sx, sy] = FIRE[3]
    out = im.copy()
    po = out.load()
    for y in range(32):
        for x in range(20):
            if px[x, y][3]:
                continue
            if any(0 <= x + dx < 20 and 0 <= y + dy < 32 and px[x + dx, y + dy][3] and px[x + dx, y + dy] not in (rgb(INK),) and y + dy < yt
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                po[x, y] = rgb(INK) if y > 6 else po[x, y]
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for f in range(3):
        d = ember_drum(f)
        assert set(d.getchannel("A").tobytes()) <= {0, 255}
        d.save(OUT / f"ember_drum_{f}.png")
    for area in RAMPS:
        for lit in (False, True):
            s = shaft(area, lit)
            assert set(s.getchannel("A").tobytes()) <= {0, 255}
            s.save(OUT / f"beacon_shaft_{area}_{'lit' if lit else 'dim'}.png")
    tiles = []
    for area in RAMPS:
        bp, ox, oy = BACKS[area]
        back = Image.open(ROOT / bp).convert("RGBA").crop((ox, oy, ox + 80, oy + 64))
        for lit in (False, True):
            b = make(area, lit)
            name = f"beacon_{area}_{'lit' if lit else 'dim'}.png"
            b.save(OUT / name)
            t = back.copy()
            t.alpha_composite(b, ((80 - W) // 2, 64 - H - 4))
            tiles.append(t.convert("RGB").resize((240, 192), Image.NEAREST))
    sheet = Image.new("RGB", (6 * 248, 2 * 200), (11, 9, 18))
    for i, t in enumerate(tiles):
        area_i, lit = divmod(i, 2)
        sheet.paste(t, (area_i * 248, lit * 200))
    sheet.save(ROOT / "proofs/r63/a/beacons_3x.png")
    print("wrote", OUT, ROOT / "proofs/r63/a/beacons_3x.png")


if __name__ == "__main__":
    main()
