"""Run 29 W: the Sapheart's arena painted from the Forest's own painting (item 2, take 1; LESSONS: painted bands beat code layers; the lead's
critic: "the arena painting must continue the Forest's"). Two depth bands cut from the Forest's painted strips at one camera place:
  back = p0 + gwf (the Greatwood far) + l3 (the mid trees with the shafts' light painted in), at their own scroll;
  mid  = l5 (the near trees; a dark trunk behind the heart's rest point, x ~470).
No code trunks, no fog bars. play = Run 28's floor (the Forest's loam and roots) without the flat teal wall plate on the left (the tiles
stay the collision); the root shelves are kept until their redraw. fg = Run 28's canopy edge.
  python tools/r29/w_arena29.py [--left=3200]
Writes art/arenas/forest/sapheart/arena_{back,mid,play,fg}.png + arena.json.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "arenas" / "forest"
OUT = SRC / "sapheart"
W, H = 640, 360
LEDGE_TOP = 22
MIST = (72, 112, 104)  ## the Forest's shaft mist (l3's lit air): take 2 leaned to it and the ring went 51 -> 58 (the hero's lit pixels ~82: worse)
SHADE = (14, 30, 36)  ## the Forest's floor gloom (the calm band leans to it: the hero reads light on dark, as in Run 28's arena, ring ~28)  ## the ledge drawing's walkable top row


def strip(name: str, left: float, scroll: float) -> Image.Image:
    im = Image.open(SRC / f"{name}.png").convert("RGBA")
    x = int(round(left * scroll))
    return im.crop((x, 360, x + W, 360 + H))


ARGS: dict = {}


def calm_band(im: Image.Image, k: float, tone: str = "shade") -> Image.Image:
    """The calm, cool band behind the fighters (CLAUDE.md "Arenas"; the value check: the hero's luma vs the 32 px around him >= 25):
    the band's colours drawn toward the Forest's own mist (sampled from its light shafts) the nearer the floor, as air between the
    trunks would; a grade baked into the painting (no code fog bar, no alpha). k = the share at the floor line; 0 above y 140."""
    if k <= 0.0:
        return im
    a = np.array(im).astype(np.float32)
    y = np.arange(H, dtype=np.float32)[:, None]
    y0, y1 = float(ARGS.get("band_y0", 140)), float(ARGS.get("band_y1", 300))
    t = np.clip((y - y0) / (y1 - y0), 0.0, 1.0)
    t = t * t * (3.0 - 2.0 * t) * k
    mist = np.array(SHADE if tone == "shade" else MIST, dtype=np.float32)
    a[..., :3] = a[..., :3] * (1.0 - t[..., None]) + mist * t[..., None]
    return Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8))


def under_boss(im: Image.Image, k: float) -> Image.Image:
    """Take 6 (the fresh critic, 3/5): "the hero vanishes under the boss" and "the two arched trunks read as one tree pasted twice": the
    back band behind the heart's fight zone (centre x 450, y 215; the hero fights at x 400-460, y 190-320) drawn toward the floor gloom,
    flatter and darker the nearer the centre (a smooth falloff, pixel-solid: a grade, no alpha), so the centre arch tree becomes a dark
    shape and the hero's lit pixels stand on it."""
    if k <= 0.0:
        return im
    a = np.array(im).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    d = np.sqrt(((xx - 450.0) / 170.0) ** 2 + ((yy - 215.0) / 150.0) ** 2)
    t = np.clip(1.0 - d, 0.0, 1.0)
    t = t * t * (3.0 - 2.0 * t) * k
    sh = np.array(SHADE, dtype=np.float32)
    lum = 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]
    flat = sh + (lum[..., None] - lum.mean()) * 0.25  # flatter: the band's own detail kept at a quarter of its contrast
    a[..., :3] = a[..., :3] * (1.0 - t[..., None]) + flat * t[..., None]
    return Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8))


def main() -> None:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    ARGS.update(args)
    left = float(args.get("left", 3200))
    OUT.mkdir(parents=True, exist_ok=True)
    back = Image.new("RGBA", (W, H), (0x12, 0x24, 0x2F, 255))
    for name, s in (("p0", 0.0), ("gwf", 0.12), ("l3", 0.5)):
        back.alpha_composite(strip(name, left, s))
    if "swap_x" in args:  # take 6 (the critic: "two arched trunks read as one tree pasted twice"): another of l3's own trunks (its mossy
        # bole at l3 x 1530-1640, a different drawing) stands in front of the left arch, so the twins never show together
        l3 = Image.open(SRC / "l3.png").convert("RGBA")
        back.alpha_composite(l3.crop((1540, 360, 1626, 720)), (int(args["swap_x"]), 0))
    haze = float(args.get("haze", 0.0))
    back = calm_band(back, haze)
    back = under_boss(back, float(args.get("boss_k", 0.0)))
    back.save(OUT / "arena_back.png")
    calm_band(strip("l5", left, 0.85), haze * float(args.get("mid_k", 0.8))).save(OUT / "arena_mid.png")
    play = np.array(Image.open(SRC / "arena_play.png").convert("RGBA"))
    play[:316, :44, 3] = 0  # the flat teal wall plate: the near trunks are the wall now
    for x0, x1 in ((140, 245), (396, 500)):
        play[:316, x0:x1, 3] = 0  # the flat teal planks and their legs (the critic): the root ledges instead
    pl = Image.fromarray(play)
    ledge = Image.open(ROOT / "art" / "wip" / "r29w" / "gen" / "ledge_3.png").convert("RGBA")  # PixelLab, style = the Forest (log: W 12:42)
    pl.alpha_composite(ledge, (129, 264 - LEDGE_TOP))  # its mossy top on the shelf's top (y 264), centred on x 152-232
    pl.alpha_composite(ledge.transpose(Image.FLIP_LEFT_RIGHT), (384, 264 - LEDGE_TOP))  # x 408-488, grown from the right
    pl.save(OUT / "arena_play.png")
    Image.open(SRC / "arena_fg.png").convert("RGBA").save(OUT / "arena_fg.png")
    (OUT / "arena.json").write_text(json.dumps({"made_by": "tools/r29/w_arena29.py", "forest_left": left,
                                                "bands": {"back": ["p0", "gwf", "l3"], "mid": ["l5"]}}, indent=1), encoding="utf-8")
    print("W ARENA29", OUT, "left", left)


if __name__ == "__main__":
    main()
