"""Run 57 lane D: the context canvases for X11 (the MOONSHOT wreck pieces: WORLD > R57 MOONSHOT keeps a broken turret or pod on the floor).
Canvas 256 x 192: a strip of our play floor (art/arenas/wasteland57/play_00.png, its walk line at y FLOOR), the hero standing at the left, and
today's piece (the turret's dark drawing upside down / the torn pod rack, as R57ArenaArt.wreck_piece shows them) lying on the line in the middle.
The mask = the piece's box grown 10 px, above the walk line only (the piece is redrawn lying; the floor is kept).
Writes tools/r57d/src/work/x11<t|p>_src.png + _mask.png.
python tools/r57d/wcanvas57.py"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
W = ROOT / "tools/r57d/src/work"
FLOOR = 150
D = json.loads((ROOT / "data/bosses/r57_boss_rig.json").read_text(encoding="utf-8"))


def piece(kind: str) -> Image.Image:
    if kind == "t":
        w, h = D["turret"]["cell"]
        im = Image.open(ROOT / "assets/bosses/wasteland/r57/turret.png").convert("RGBA").crop((16 * w, 3 * h, 17 * w, 4 * h))
    else:
        w, h = D["pod"]["cell"]
        row = D["rot_steps"].index(0)
        im = Image.open(ROOT / "assets/bosses/wasteland/r57/pod.png").convert("RGBA").crop((4 * w, row * h, 5 * w, (row + 1) * h))
    return im.crop(im.getbbox())


def main() -> None:
    W.mkdir(parents=True, exist_ok=True)
    floor = Image.open(ROOT / "art/arenas/wasteland57/play_00.png").convert("RGBA").crop((200, 0, 456, 192 - FLOOR))
    hero = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
    for k in ("t", "p"):
        c = Image.new("RGBA", (256, 192), (0, 0, 0, 0))
        c.alpha_composite(floor, (0, FLOOR))
        c.alpha_composite(hero, (14 - 21, FLOOR - 60))
        pc = piece(k)
        x0 = 150 - pc.width // 2
        y0 = FLOOR - pc.height
        c.alpha_composite(pc, (x0, y0))
        m = np.zeros((192, 256), bool)
        m[max(0, y0 - 10):FLOOR, max(60, x0 - 10):min(256, x0 + pc.width + 10)] = True
        c.save(W / f"x11{k}_src.png")
        o = np.zeros((192, 256, 3), np.uint8)
        o[m] = 255
        Image.fromarray(o).save(W / f"x11{k}_mask.png")
        print(k, "piece", pc.size, "at", x0, y0, "mask px", int(m.sum()))


if __name__ == "__main__":
    main()
