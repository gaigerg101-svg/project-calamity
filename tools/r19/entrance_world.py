#!/usr/bin/env python3
"""Run 19 lane C: the academy's great doors for lane B's entrance cutscene (res://art/arenas/entrance/doors/, the CinemaBackdrop
contract). No mock-up is read; the pieces are PixelLab TEXT-ONLY (docs/pixellab_log_r19.md): the portal (pl19_portal: a deep pointed
archway with saints in niches, two lanterns, wet threshold steps) and the double doors (pl19_double_door_0: carved oak, iron hinges, a
warm line of candle light in the gap), cut to the portal's own doorway and split into two leaves.
Frame: 640 x 360 (parallax 1 = the stage); the portal stands in the middle, its steps at the bottom; the doorway is x 292..349,
y 172..301 (the leaves' hinges at its two sides, the gap at x 320).
  00_sky.png         the storm night (the shared far sky, storm state), screen-fixed
  10_nave.png        the Hall's west end seen through the doorway (its own layers composed: the far nave, the colonnade, the near wall
                     with a candelabrum): what shows as the leaves open (parallax 0.85: deeper than the door)
  20_portal.png      the facade: the portal with its doorway cut open, its outer stone carried out to the frame's edges
  40_door_l.png, 41_door_r.png   the two leaves, each in its own PNG at its place in the doorway (lane B opens them)
    python tools/r19/entrance_world.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r18"))
import kit  # noqa: E402

ROOT = kit.ROOT
OUT = ROOT / "art/arenas/entrance/doors"
PX, PY = 192, 104  # the portal's top-left in the frame
DOOR = (100, 68, 157, 197)  # the doorway in the portal piece: x0, apex y, x1, bottom y
SPRING = 105  # where the doorway's sides stop being straight


def doorway_mask() -> np.ndarray:
    m = np.zeros((256, 256), bool)
    x0, ya, x1, yb = DOOR
    cx, hw = (x0 + x1) / 2.0, (x1 - x0) / 2.0
    for y in range(ya, yb + 1):
        if y >= SPRING:
            w = hw
        else:
            u = (SPRING - y) / float(SPRING - ya)
            w = hw * math.sqrt(max(0.0, 1.0 - u * u))
        for x in range(int(cx - w), int(cx + w) + 1):
            m[y, x] = True
    return m


def save(im: Image.Image, name: str, used: list[str]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    p = OUT / name
    im.save(p)
    kit.record(p, "tools/r19/entrance_world.py", used)
    print("wrote", p, im.size)


def main() -> None:
    mask = doorway_mask()
    # 00 the storm sky
    sky = Image.open(ROOT / "art/arenas/shared/s0/far.png").convert("RGBA").crop((300, 0, 1004, 300))
    save(kit.snap(sky, gain=0.8), "00_sky.png", ["the shared far sky, storm state (tools/r18/sky.py)"])
    # 20 the facade: the portal, its doorway cut out, its outer stone columns carried to the frame's edges (mirrored copies)
    portal = Image.open(ROOT / "art/kit/src/pl19_portal.png").convert("RGBA")
    a = np.asarray(portal).copy()
    a[mask, 3] = 0
    portal = Image.fromarray(a, "RGBA")
    fac = Image.new("RGBA", (640, 360), (0, 0, 0, 0))
    # Run 19 (the B2 critic: "one niche-and-statue block repeated about 30 times reads as tiled wallpaper"): beside the portal one statue
    # column each side, then the academy's plain coursed wall (the Cloister tower's own ashlar, a step darker) broken by buttresses every
    # 96-120 px (a lit edge, a shadowed face, a sloped weathering cap), and the portal's wet steps carried on along the bottom
    left = portal.crop((0, 0, 40, 256))
    right = portal.crop((216, 0, 256, 256))
    wall = kit.snap(Image.open(ROOT / "art/arenas/ledge/pieces/wall.png").convert("RGBA"), gain=0.72)
    steps = portal.crop((48, 196, 208, 256))
    band = Image.new("RGBA", (640, 256), (0, 0, 0, 0))
    for yy in range(0, 196, wall.height):
        for xx in range(0, 640, wall.width):
            band.alpha_composite(wall.crop((0, 0, wall.width, min(wall.height, 196 - yy))), (xx, yy))
    k = 0
    for xx in range(-60, 700, steps.width):
        band.alpha_composite(steps if k % 2 == 0 else steps.transpose(Image.FLIP_LEFT_RIGHT), (xx, 196))
        k += 1
    edge_c, face_c, dark_c = kit.c("yard_03"), kit.c("yard_02"), kit.c("gate_01")
    # the parapet: a cornice line and merlons along the wall's top (no flat edge against the sky)
    for xx in range(640):
        band.putpixel((xx, 0), edge_c)
        band.putpixel((xx, 1), dark_c)
    merl = Image.new("RGBA", (640, 8), (0, 0, 0, 0))
    for mx in range(0, 640, 18):
        for yy in range(8):
            for xx in range(10):
                merl.putpixel((mx + xx, yy) if mx + xx < 640 else (639, yy), edge_c if yy == 0 or xx == 0 else (dark_c if xx == 9 else face_c))
    # a tall lancet window each side, dark glass with a dim warm light low in it (the Hall's candles), a mullion down the middle
    def lancet(img: Image.Image, cx: int, top: int, w: int, h: int) -> None:
        for yy in range(h):
            hw = w // 2 if yy > w // 2 else int((w // 2) * ((yy + 1) / (w // 2 + 1)) ** 0.5)
            for xx in range(-hw, hw + 1):
                warm = yy > h * 0.55 and (xx + yy) % 2 == 0
                col = kit.c("#8a4410") if warm and yy > h * 0.8 else (kit.c("#5a3a14") if warm else kit.c("gate_02"))
                if xx == 0 or abs(xx) == hw:
                    col = dark_c
                img.putpixel((cx + xx, top + yy), col)
        for xx in range(-w // 2 - 2, w // 2 + 3):  # the sill
            img.putpixel((cx + xx, top + h), edge_c)
    for cx in (PX - 40 - 74, PX + 256 + 60):
        if 12 < cx < 628:
            lancet(band, cx, 46, 14, 84)
    def buttress(img: Image.Image, bx: int, w: int, top: int) -> None:
        for yy in range(top, 200):
            for xx in range(w):
                col = edge_c if xx == 0 else (dark_c if xx >= w - 2 else face_c)
                if (yy - top) % 16 == 15 and 0 < xx < w - 2:
                    col = dark_c  # its courses
                img.putpixel((bx + xx, yy), col)
        for i in range(6):  # the sloped weathering cap
            for xx in range(max(0, i - 1), w):
                img.putpixel((bx + xx, top - 6 + i), edge_c if xx == max(0, i - 1) else face_c)
    for bx, w, top in ((PX - 40 - 18, 16, 40), (PX - 40 - 130, 18, 22), (PX + 256 + 2, 16, 40), (PX + 256 + 112, 18, 22)):
        if 0 <= bx < 640 - w:
            buttress(band, bx, w, top)
    fac.alpha_composite(band, (0, PY))
    fac.alpha_composite(merl, (0, PY - 8))
    fac.alpha_composite(left, (PX - 40, PY))
    fac.alpha_composite(right, (PX + 256, PY))
    fac.alpha_composite(portal, (PX, PY))
    save(kit.snap(fac, gain=0.95), "20_portal.png", ["pl19_portal", "the Cloister's tower ashlar (ledge/pieces/wall.png)", "code: buttresses"])
    # 10 the nave beyond: the Hall's own layers composed at its west end (the far nave, the colonnade, the near wall), around a candelabrum
    ch = ROOT / "art/arenas/chamber/s0"
    hall = Image.new("RGBA", (1152, 568), (11, 9, 18, 255))
    for n, dx in (("far.png", 192), ("mid_far.png", 128), ("mid_near.png", 0)):
        im = Image.open(ch / n).convert("RGBA")
        hall.alpha_composite(im, (dx, 568 - im.height))
    nave = hall.crop((120, 568 - 64 - 200, 120 + 120, 568 - 64))  # 120 x 200, the floor line near its bottom
    save(nave, "10_nave.png", ["the Hall's s0 layers (tools/r18/hall_rich.py)"])
    # 40 / 41 the leaves: the double doors cut to the doorway (their bottom on its sill, centred), split at the gap
    dd = Image.open(ROOT / "art/kit/src/pl19_double_door_0.png").convert("RGBA")
    x0, ya, x1, yb = DOOR
    dw = x1 - x0 + 1
    dh = yb - ya + 1
    # the door piece's own leaves are inside its stone frame: take its middle columns and its bottom rows
    bb = dd.getbbox()
    # centred on the gap's warm line (the piece's own crack, x 27), so each leaf is the piece's own leaf (its stone frame stays outside)
    crack = 27
    src = dd.crop((crack - dw // 2, dd.height - dh - 2, crack - dw // 2 + dw, dd.height - 2))
    cut = np.asarray(src).copy()
    flat = (cut[..., 0] == 55) & (cut[..., 1] == 55) & (cut[..., 2] == 55)  # the piece's flat backdrop over its arch: the doorway's own dark
    cut[flat, :3] = (8, 9, 13)
    sub = mask[ya:yb + 1, x0:x1 + 1]
    cut[~sub, 3] = 0
    leaves = Image.fromarray(cut, "RGBA")
    half = dw // 2
    l_im = Image.new("RGBA", (640, 360), (0, 0, 0, 0))
    r_im = Image.new("RGBA", (640, 360), (0, 0, 0, 0))
    l_im.alpha_composite(leaves.crop((0, 0, half, dh)), (PX + x0, PY + ya))
    r_im.alpha_composite(leaves.crop((half, 0, dw, dh)), (PX + x0 + half, PY + ya))
    save(l_im.crop(l_im.getbbox()), "40_door_l.png", ["pl19_double_door_0"])
    save(r_im.crop(r_im.getbbox()), "41_door_r.png", ["pl19_double_door_0"])
    lb, rb = l_im.getbbox(), r_im.getbbox()
    layers = [{"file": "00_sky.png", "parallax": 0.05, "x": -32, "y": -20, "tile_x": False},
              {"file": "10_nave.png", "parallax": 0.85, "x": PX + (x0 + x1) // 2 - 60, "y": PY + yb - 200 + 6, "tile_x": False},
              {"file": "20_portal.png", "parallax": 1.0, "x": 0, "y": 0, "tile_x": False},
              {"file": "40_door_l.png", "parallax": 1.0, "x": lb[0], "y": lb[1], "tile_x": False},
              {"file": "41_door_r.png", "parallax": 1.0, "x": rb[0], "y": rb[1], "tile_x": False}]
    (OUT / "layers.json").write_text(json.dumps({"_about": "Run 19 lane C (tools/r19/entrance_world.py): the academy's great doors for lane B's entrance; frame 640x360; the doorway x 292..349, y 172..301; the leaves' hinges at the doorway's sides, the gap at x 320",
                                                 "doorway": [PX + x0, PY + ya, PX + x1, PY + yb], "layers": layers}, indent=1), encoding="utf-8")
    print("wrote layers.json", layers[3], layers[4])


if __name__ == "__main__":
    main()
