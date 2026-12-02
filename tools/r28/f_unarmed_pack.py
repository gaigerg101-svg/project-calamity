"""Run 28 lane F: packs the empty-handed kit's PixelLab takes (assets/wip/r28f/unarmed/takes/<take>/f*.png, 112x80, the idle at (24, 12))
into the hero's clip format: one strip per clip at assets/hero/unarmed/<clip>.png (cells 80x64, anchor [40, 59] = the idle's feet)
and its JSON at data/anim/hero_pl/<clip>.json (cell, anchor, drawings, holds, ticks, feet_x, front_foot_x), read by HeroPLVisual.
Palette: every pixel snapped to art/palette.json; alpha 0/255.

    python tools/r28/f_unarmed_pack.py
"""
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TAKES = ROOT / "assets/wip/r28f/unarmed/takes"
OUT = ROOT / "assets/hero/unarmed"
CLIPS_DIR = ROOT / "data/anim/hero_pl"
CELL = (80, 64)
ORIGIN = (16, 12)  # the 80x64 window inside the 112x80 take: the idle's anchor (56, 71) -> (40, 59)
ANCHOR = (40, 59)

# clip -> (take, [(frame index, hold ticks, name, dy)])
CLIPS = {
    "unarmed_punch_1": ("punch1_a", [(0, 2, "guard", 0), (1, 2, "wind", 0), (2, 2, "strike", 0), (3, 3, "hold", 0), (4, 3, "back", 0), (5, 3, "end", 0)]),
    "unarmed_punch_2": ("punch2_a", [(0, 2, "guard", 0), (1, 2, "wind", 0), (2, 2, "strike", 0), (3, 3, "hold", 0), (4, 3, "back", 0), (5, 3, "end", 0)]),
    "unarmed_kick": ("kick_a", [(0, 2, "guard", 0), (1, 3, "chamber", 0), (2, 3, "strike", 0), (3, 4, "hold", 0), (4, 3, "back", 0), (5, 3, "end", 0)]),
    # the air kick was drawn 6 px high in its cell: dy 6 puts its head where the idle's is (the body's origin, not the floor)
    "unarmed_air_kick": ("airkick_a", [(0, 2, "tuck", 6), (1, 2, "tuck_b", 6), (2, 3, "strike", 6), (3, 3, "hold", 6), (4, 3, "hold_b", 6), (0, 3, "tuck_out", 6)]),
}


def palette() -> list:
    d = json.loads((ROOT / "art/palette.json").read_text(encoding="utf-8"))
    cols = []

    def walk(o: object) -> None:
        if isinstance(o, dict):
            h = o.get("hex")
            if isinstance(h, str) and h.startswith("#") and len(h) == 7:
                cols.append(tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)))
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)
    walk(d)
    return cols


PAL = palette()


def snap(c: tuple) -> tuple:
    return min(PAL, key=lambda p: (p[0] - c[0]) ** 2 + (p[1] - c[1]) ** 2 + (p[2] - c[2]) ** 2)


def clean(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    px = im.load()
    cache: dict = {}
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
            else:
                k = (r, g, b)
                if k not in cache:
                    cache[k] = snap(k)
                px[x, y] = cache[k] + (255,)
    return im


def feet(im: Image.Image) -> tuple:
    """x of the lowest opaque row's leftmost and rightmost pixel (the feet), cell coordinates."""
    bb = im.getbbox()
    if bb is None:
        return (ANCHOR[0], ANCHOR[0])
    y = bb[3] - 1
    xs = [x for x in range(im.width) if im.getpixel((x, y))[3] > 0]
    return (float(min(xs)), float(max(xs)))


def main() -> None:
    for clip, (take, rows) in CLIPS.items():
        strip = Image.new("RGBA", (CELL[0] * len(rows), CELL[1]), (0, 0, 0, 0))
        drawings, holds, fx, ffx = [], [], [], []
        for i, (fi, hold, name, dy) in enumerate(rows):
            src = clean(Image.open(TAKES / take / f"f{fi}.png"))
            cell = Image.new("RGBA", CELL, (0, 0, 0, 0))
            cell.alpha_composite(src.crop((ORIGIN[0], ORIGIN[1] - dy, ORIGIN[0] + CELL[0], ORIGIN[1] - dy + CELL[1])))
            strip.alpha_composite(cell, (i * CELL[0], 0))
            drawings.append({"name": name, "src": f"assets/wip/r28f/unarmed/takes/{take}/f{fi}.png", "hold": hold, "shift": [0, dy]})
            holds.append(hold)
            a, b = feet(cell)
            fx.append(a)
            ffx.append(b)
        strip.save(OUT / f"{clip}.png")
        info = {"cell": list(CELL), "anchor": list(ANCHOR), "drawings": drawings, "loop": False, "holds": holds, "ticks": sum(holds), "clip": clip,
                "feet_x": fx, "front_foot_x": ffx,
                "note": "Run 28 lane F: the empty-handed kit, rig-driven skeleton (tools/r28/f_unarmed_poses.py curves -> PixelLab animate_with_skeleton_v3 "
                        "on the idle drawing), packed by tools/r28/f_unarmed_pack.py; strip in assets/hero/unarmed/ (HeroPLVisual.UNARMED_DIR)"}
        (CLIPS_DIR / f"{clip}.json").write_text(json.dumps(info, indent=1), encoding="utf-8")
        print(clip, len(rows), "drawings,", sum(holds), "ticks, max hold", max(holds))


if __name__ == "__main__":
    main()
