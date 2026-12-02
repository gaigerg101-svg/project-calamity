"""Run 62 D: the boss remnants (something left where each route boss died), picked IN CONTEXT on its arena at the floor line.

python tools/r62d/remnants.py grid           -> proofs/r62/d/remnants/grid_<kind>.png (16 candidates each on the arena, 2x)
python tools/r62d/remnants.py build k=i ...  -> art/bosses/r62/remnant_<kind>.png (trimmed, alpha 0/255, no gold) + a 1x / 3x look
The anchor of every file is its BOTTOM CENTRE (the floor line).
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import map_parts as mp  # noqa: E402  (hard_alpha, de_gold)

ROOT = Path(__file__).resolve().parents[2]
RD = ROOT / "proofs/r62/d/remnants"
OUT = ROOT / "art/bosses/r62"
## the context still (composed from the arena's own layers) and where the remnant's bottom centre sits on it
SPOT = {"serpent": (300, 320), "rimefang": (300, 289), "procession": (200, 290), "headmaster": (300, 297)}


LIFT = {"headmaster": 1.3}  ## the dark crook vanished against the hall's dark shelves at 1x


def trimmed(kind: str, idx: int) -> tuple[Image.Image, int]:
    im = mp.hard_alpha(Image.open(RD / ("c_%s" % kind) / ("c%02d.png" % idx)))
    im = mp.lift(im, LIFT.get(kind, 1.0))
    im, ng = mp.de_gold(im)
    bb = im.getbbox()
    return (im.crop(bb) if bb else im), ng


def on_ctx(kind: str, im: Image.Image, sink: int = 2) -> Image.Image:
    ctx = Image.open(RD / ("ctx_%s.png" % kind)).convert("RGBA")
    x, y = SPOT[kind]
    ctx.alpha_composite(im, (x - im.width // 2, y - im.height + sink))
    return ctx


def grid() -> None:
    for kind in SPOT:
        tiles = []
        for i in range(32):
            if not (RD / ("c_%s" % kind) / ("c%02d.png" % i)).exists():
                continue
            im, _ = trimmed(kind, i)
            x, y = SPOT[kind]
            c = on_ctx(kind, im).crop((x - 80, y - 80, x + 80, y + 20)).resize((320, 200), Image.NEAREST)
            tiles.append((i, c))
        sheet = Image.new("RGB", (4 * 330, ((len(tiles) + 3) // 4) * 214), (24, 24, 28))
        from PIL import ImageDraw
        d = ImageDraw.Draw(sheet)
        for n, (i, t) in enumerate(tiles):
            sheet.paste(t.convert("RGB"), ((n % 4) * 330, (n // 4) * 214 + 12))
            d.text(((n % 4) * 330 + 2, (n // 4) * 214), str(i), fill=(255, 255, 0))
        sheet.save(RD / ("grid_%s.png" % kind))
        print(RD / ("grid_%s.png" % kind))


def build(picks: list[str]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    looks = []
    for p in picks:
        k, i = p.split("=")
        im, ng = trimmed(k, int(i))
        im.save(OUT / ("remnant_%s.png" % k))
        print("%s %dx%d <- c%02d (gold recoloured %d)" % (OUT / ("remnant_%s.png" % k), im.width, im.height, int(i), ng))
        looks.append(on_ctx(k, im))
    sheet = Image.new("RGB", (1280, 720))
    for n, c in enumerate(looks):
        sheet.paste(c.convert("RGB"), ((n % 2) * 640, (n // 2) * 360))
    sheet.save(RD / "remnants_1x.png")
    print(RD / "remnants_1x.png")


if __name__ == "__main__":
    if sys.argv[1] == "grid":
        grid()
    else:
        build(sys.argv[2:])
