#!/usr/bin/env python3
"""Run 18 lane B: the hand catch close-up's FRONT layers. For each drawing of the hand closing (assets/approved/cutscenes/hand_catch/hand_<k>.png,
snapped to art/palette.json from the PixelLab chain logged in docs/pixellab_log_r18.md, aligned on the wrist), the curled fingers draw IN FRONT
of the hero lying in the palm (hand_<k>_front.png) and the palm behind him. Pass 1 took "the pixels that changed from the open hand": the
generator re-shades every drawing, so the whole palm counted. Pass 2: from drawing 3 on (the fingers are over him) every pixel above the
palm's crease row FRONT_Y is front; drawings 0-2 have none (the fingers are still up and out).
  python -I tools/r18b/hand_catch_layers.py"""
from pathlib import Path
from PIL import Image
D = Path(__file__).resolve().parents[2] / "assets" / "approved" / "cutscenes" / "hand_catch"
FRONT_Y = 124  ## hand px: the palm's crease row (proofs/r18/b/hand_grid.png); he lies with his back on the palm just above it
h0 = Image.open(D / "hand_0.png").convert("RGBA")
p0 = h0.load()
for k in range(0, 7):
    hk = Image.open(D / f"hand_{k}.png").convert("RGBA")
    pk = hk.load()
    out = Image.new("RGBA", hk.size, (0, 0, 0, 0))
    po = out.load()
    n = 0
    if k >= 3:
        for y in range(FRONT_Y):
            for x in range(hk.width):
                c = pk[x, y]
                if c[3]:
                    po[x, y] = c
                    n += 1
    out.save(D / f"hand_{k}_front.png")
    print(k, n)


# Pass 3 (the lead, B1: "the closed grip holds one drawing 24+ ticks"): two squeeze drawings of the fist, made from drawing 6 by hand: the
# fingers above the palm crease (the front layer's rows) pressed 1 and 2 px down into the palm and 1 px in (the knuckles tighten), the palm
# and wrist unchanged. hand_7 / hand_8 (+ their front layers). And the generator's loose gold dust specks (gold means parry) are removed.
def _squeeze(src: Image.Image, dy: int, dx_in: int) -> Image.Image:
    out = src.copy()
    sp, op = src.load(), out.load()
    bb = src.getbbox()
    cx = (bb[0] + bb[2]) // 2
    for y in range(FRONT_Y):
        for x in range(src.width):
            op[x, y] = (0, 0, 0, 0)
    for y in range(FRONT_Y - 1, -1, -1):
        for x in range(src.width):
            c = sp[x, y]
            if not c[3]:
                continue
            nx = x + (dx_in if x < cx else -dx_in)
            ny = min(y + dy, FRONT_Y + dy - 1)
            if 0 <= nx < src.width and 0 <= ny < src.height and not (ny >= FRONT_Y and sp[nx, ny][3]):
                op[nx, ny] = c
    return out


GOLDS = {(255, 201, 52), (224, 138, 20), (255, 240, 138), (242, 169, 59), (138, 68, 16), (176, 141, 87)}
for k in range(0, 7):
    p = D / f"hand_{k}.png"
    im = Image.open(p).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] and px[x, y][:3] in GOLDS:
                near = sum(1 for dx in (-1, 0, 1) for dy in (-1, 0, 1) if (dx or dy) and 0 <= x + dx < im.width and 0 <= y + dy < im.height and px[x + dx, y + dy][3])
                if near <= 2:
                    px[x, y] = (0, 0, 0, 0)  # a loose speck of gold dust
    im.save(p)
h6 = Image.open(D / "hand_6.png").convert("RGBA")
for k, (dy, dxi) in ((7, (1, 1)), (8, (2, 1))):
    hk = _squeeze(h6, dy, dxi)
    hk.save(D / f"hand_{k}.png")
    front = Image.new("RGBA", hk.size, (0, 0, 0, 0))
    fp, kp = front.load(), hk.load()
    for y in range(FRONT_Y + dy):
        for x in range(hk.width):
            if kp[x, y][3]:
                fp[x, y] = kp[x, y]
    front.save(D / f"hand_{k}_front.png")
    print("squeeze", k)
