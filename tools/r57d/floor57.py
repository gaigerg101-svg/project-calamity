"""Run 57 lane D: the PLAY layer's floor pieces (W's chunks are greybox): canvases for inpaint_image, the walk line FLAT at canvas y 150 (the mask's top
edge IS the walk line, so the drawn floor's top matches the collision exactly: nothing floats, nothing sinks). Piece 0: our kept Eye play picture's
left 96 px as the style context, the hero and the machine standing on the line; piece k > 0: the previous piece's right 128 px as context.
python tools/r57d/floor57.py 0            -> proofs/r57/d/work/floor0_src.png + floor0_mask.png
python tools/r57d/floor57.py <k> <prev png> -> floorK_src.png + floorK_mask.png"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
W = ROOT / "proofs/r57/d/work"
LINE = 150
CW, CH = 512, 224


def main() -> None:
    k = int(sys.argv[1])
    c = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    m = np.zeros((CH, CW, 3), np.uint8)
    if k == 0:
        play = Image.open(ROOT / "art/arenas/wasteland/eye42/play_00.png").convert("RGBA")
        c.alpha_composite(play.crop((0, 249 - LINE, 96, 249 - LINE + CH)), (0, 0))
        sys.path.insert(0, str(ROOT / "tools/r57d"))
        import compose57 as C  # noqa: E402
        c.alpha_composite(C.draw("stand", 0, aim_deg=0), (330 - 120, LINE - 172))
        hero = Image.open(ROOT / "assets/approved/hero_pl/idle.png").convert("RGBA").crop((0, 0, 64, 64))
        c.alpha_composite(hero, (150 - 32, LINE - 60))
        m[LINE:, 96:] = 255
    else:
        prev = Image.open(sys.argv[2]).convert("RGBA")
        piece = prev.crop((prev.width - 128, 0, prev.width, CH))
        c.alpha_composite(piece, (0, 0))
        m[LINE:, 128:] = 255
    c.save(W / f"floor{k}_src.png")
    Image.fromarray(m).save(W / f"floor{k}_mask.png")
    print("floor", k, "canvas", c.size)


if __name__ == "__main__":
    main()
