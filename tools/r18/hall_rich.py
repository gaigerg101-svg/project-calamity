#!/usr/bin/env python3
"""Run 18 lane C, RICH HALL (GG, live: "background looks awful!!!"; the lead: warm lit stone against violet shadow, 3-4 depths, carved
detail, stained-glass colour, big light shafts). Same kit rule: PixelLab TEXT-ONLY pieces, now snapped to the palette keeping their own
hues (kit.snap) instead of flattened to one dark ramp. No mock-up is read.

  far       768 x 400   the far nave: two PixelLab nave-wall scenes side by side (a lit colonnade with glowing windows and candles; a
                        gallery bay with crimson banners and a lit rose), the vault on top. Dimmed a step (it is the farthest).
  mid_far   896 x 440   the colonnade: warm-lit clustered piers on a rhythm, carved arches between them (open: the far nave shows
                        through), the triforium and the vault above.
  mid_near  1152 x 568  the near wall at the room's speed: dark near piers with a lit rim, the four tall stained-glass windows (jewel
                        colours) at world x 176/400/624/848, the rose window over the breach, crimson banners, a niche with an angel and
                        candles, a bookshelf, ivy from the sills, iron candelabra on the floor (their flames are the game's candle lights).
    python tools/r18/hall_rich.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kit  # noqa: E402
from kit import Canvas, c  # noqa: E402
import hall  # noqa: E402

ROOT = kit.ROOT
OUT = ROOT / "art/arenas/chamber"
S = kit.load_piece


def far() -> Canvas:
    W, H, FL = 768, 400, 340
    cv = Canvas(W, H, c("night"))
    vault = kit.snap(S("pl_vault"), gain=1.25, gamma=0.9)
    for x in range(-40, W, 320):
        cv.paste(vault, x, 0)
    # (the critic, B1: "push the back wall 2 values darker and cooler"; "close the panel seam")
    a = kit.snap(S("pl_wall_a"), gain=1.0, gamma=0.95, warm=-0.1)
    b = kit.snap(S("pl_wall_b"), gain=1.0, gamma=0.95, warm=-0.1)
    cv.paste(a, -16, FL - 300)
    cv.paste(b, 384, FL - 300)
    seam = kit.snap(S("pl_pier").crop((4, 6, 76, 351)), gain=0.75, warm=-0.1)  # a far pier stands over the join of the two scenes
    cv.paste(seam, 384 - seam.size[0] // 2, FL - seam.size[1] + 8)
    cv.paste(seam.crop((0, 60, seam.size[0], 200)), 384 - seam.size[0] // 2, FL - seam.size[1] - 132)
    cv.rect(0, FL, W, H - FL, c("yard_01"))
    cv.rect(0, FL, W, 1, c("dream_03"))
    kit.calm_band(cv, FL - 130, FL, dark=0.62, desat=0.75)
    return cv


def mid_far() -> Canvas:
    W, H, FL = 896, 440, 380
    cv = Canvas(W, H)
    vault = kit.snap(S("pl_vault"), gain=1.45, gamma=0.85)
    for x in range(-100, W, 320):
        cv.paste(vault, x, -30)
    tri = kit.snap(S("pl_triforium").crop((8, 0, 312, 120)), gain=1.6, gamma=0.8, warm=0.08)
    for x in range(-60, W, 304):
        cv.paste(tri, x, 70)
    pier = kit.snap(S("pl_pier").crop((4, 6, 76, 351)), gain=1.3, gamma=0.9, warm=0.1)
    arch = kit.clear_region(S("pl_arch", keep_largest=True), [(100, 120), (100, 60), (100, 170)], tol=0.08)
    arch = kit.snap(arch, gain=1.3, gamma=0.9, warm=0.1).crop((40, 0, 160, 189))
    for x in range(10, W, 224):
        cv.paste(arch, x + 52, FL - 189)
        cv.paste(pier, x - 36, FL - pier.size[1])
    cv.rect(0, FL, W, H - FL, c("yard_01"))
    kit.calm_band(cv, FL - 140, FL, dark=0.68, desat=0.7)  # the fighters' band: a step darker than the lit columns above (the hero reads)
    kit.drop_small(cv)
    return cv


def _rimmed(im: Image.Image) -> Image.Image:
    """The candlelight on a near pier's east face: its last two opaque pixels of every row go warm (brighter low, where the candelabra
    stand), so the near piers are lit columns, not flat black."""
    im = im.copy()
    px = im.load()
    W, H = im.size
    for y in range(H):
        xs = [x for x in range(W) if px[x, y][3]]
        if not xs:
            continue
        r = max(xs)
        low = y > H - 170
        pass  # (the critic: "the pillars all have orange rim outlines"): no rim; the candle lights do the warm light in the game
    return im


## Run 20 lead (GG live 11:05, R11: "a taller backdrop and not these 2 layers stacked on each other"): one tall nave, a full-height
## PixelLab bay (pl20_tallbay_b) between every pair of piers. Run 21 lead (RETIRE_LIST R21-1): the two-storey Hall (TALL_R20 / BAYS_R20 =
## False: windows pasted on ashlar over an open arcade, the rail strip, the gallery cornice) is retired; the output is byte-identical.


def mid_near() -> Canvas:
    W, H = 1152, 568
    oy = 204
    FL = 304 + oy
    cv = Canvas(W, H)
    # the clerestory wall, warm-violet ashlar, from the top to the arcade's crown
    crown = 160 + oy
    kit.ashlar(cv, 0, 0, W, crown, ["night", "yard_02", "yard_03", "dream_03", "yard_04"], course=12, seed=55, base=2, quiet=True)
    # Run 19 C (GG's 02_hall: "the layer on top looks forced on there"): the glass is lit like the arcade below it, a night window from
    # inside (dimmer, cooler, less saturated), not a bright poster
    rose = _no_gold(kit.snap(S("pl_rose128"), gain=1.25, gamma=0.9))  # Run 19 C: its frame's gold read as parry gold at the breach
    rx, ry = hall.ROSE_C
    # the vault closes the space at the top
    vault = kit.snap(S("pl_vault"), gain=0.85)
    for x in range(-60, W, 320):
        cv.paste(vault, x, -20)
    # one tall nave: each bay from the floor to the vault, the outer walls' ashlar carried down to the floor
    tall = kit.snap(S("pl20_tallbay_b"), gain=1.0)
    kit.ashlar(cv, 0, crown, W, FL - crown, ["night", "yard_02", "yard_03", "dream_03", "yard_04"], course=12, seed=57, base=2, quiet=True)
    for a, b in zip(hall.PIER_X, hall.PIER_X[1:]):
        cv.paste(tall, (a + b) // 2 - tall.size[0] // 2, FL - tall.size[1] + 2)
    # the east wall over the rose (the Build 1 critic: "a blank wall where Desire lands"): a window and its triforium, ending on the rose
    east = kit.snap(S("pl20_bay_b"), gain=0.92)
    cv.paste(east, hall.PIER_X[-1] + 38, hall.ROSE_C[1] + oy - 64 - east.size[1] + 6)
    for x0, x1 in ((0, hall.PIER_X[0] - 20), (hall.PIER_X[-1] + 20, W)):
        kit.ashlar(cv, x0, crown, x1 - x0, FL - crown, ["night", "yard_02", "yard_03", "dream_03", "yard_04"], course=12, seed=56 + x0, base=2, quiet=True)
    cv.paste(rose, rx - 64, ry + oy - 64)
    # the niche with the angel and the bookshelf in the east bays, against the aisle wall (low, behind the fighters, warm lit)
    niche = kit.snap(S("pl_niche"), gain=1.1)
    books = kit.snap(S("pl_books"), gain=1.0)
    cv.paste(books, 30, FL - books.size[1] + 4)
    _gallery_light(cv, crown, oy)  # Run 19 C: one light for both storeys (before the near piers, so they keep their own values)
    # the near piers: dark with a lit rim (the near depth), crimson banners on two of them
    pier = _rimmed(kit.snap(S("pl_pier").crop((4, 6, 76, 351)), gain=0.95, gamma=1.0))
    banner = kit.snap(S("pl_banner_red"), gain=0.82)
    candles = []
    for i, x in enumerate(hall.PIER_X):
        px = x - pier.size[0] // 2
        y = FL - pier.size[1]
        drum = pier.crop((0, 60, pier.size[0], 200))
        yy = y - 140
        while yy > -140:
            cv.paste(drum, px, yy)
            yy -= 140
        cv.paste(pier, px, y)
        if i in (1, 3):
            cv.paste(banner, px + 8, y - 60)
    # iron candelabra on the floor between the piers (their flames are the game's candle lights)
    cand = kit.snap(S("pl_candelabra"), gain=0.8)
    for cx in (176, 624, 848):
        cv.paste(cand, cx - 32, FL - cand.size[1] + 2)
        candles.append([cx, FL - cand.size[1] + 14])
    mid_near.candles = candles
    return cv


def _no_gold(im: Image.Image) -> Image.Image:
    """Run 19 C (the lead: the walkthrough's dotted-line detector saw a gold row on the rose window's frame at the breach; gold means
    parry only): every warm saturated light pixel (hue 20-60 deg, saturation > 0.3, value > 0.45) goes to bone/cream (saturation 0.12),
    then snapped back to the palette."""
    import colorsys
    import numpy as np
    a = np.asarray(im.convert("RGBA")).copy()
    h, w = a.shape[:2]
    for y in range(h):
        for x in range(w):
            r, g, b, al = (int(v) for v in a[y, x])
            if not al:
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            if 10.0 / 360.0 <= hh <= 60.0 / 360.0 and ss > 0.22 and vv > 0.45:
                nr, ng, nb = colorsys.hsv_to_rgb(35.0 / 360.0, 0.12, vv * 0.92)
                a[y, x, :3] = (int(nr * 255), int(ng * 255), int(nb * 255))
    return kit.snap(Image.fromarray(a, "RGBA"))


def _night_glass(im: Image.Image) -> Image.Image:
    """Run 19 C: a stained-glass window seen from inside at night: value x0.72, saturation x0.6 toward a cool violet grey, then snapped."""
    import numpy as np
    a = np.asarray(im.convert("RGBA")).astype(np.float32)
    rgb = a[..., :3] / 255.0
    L = (0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2])[..., None]
    cool = np.concatenate([L * 0.86, L * 0.84, L * 1.12], axis=-1)
    rgb = (rgb * 0.6 + cool * 0.4) * 0.74
    a[..., :3] = np.clip(rgb * 255.0, 0, 255)
    return kit.snap(Image.fromarray(a.astype(np.uint8), "RGBA"))


def _gallery_light(cv: Canvas, crown: int, oy: int) -> None:
    """Run 19 C: one light for the whole wall. The upper gallery falls off into shadow toward the vault (the arcade's piers are lit from
    the floor's candles, the same warm-low / cool-high direction), and a shadow lies under the balustrade on the wall strip, so the two
    storeys read as one building under one light. Rows 0..crown: value x (0.62 at the top .. 0.95 at the crown), saturation pulled 25%
    toward the arcade's violet; the strip under the balustrade (34 px over the crown) a step darker with a 2 px drop shadow."""
    import numpy as np
    a = np.asarray(cv.im).copy().astype(np.float32)
    H = a.shape[0]
    strip0 = crown - 34
    for y in range(0, min(strip0, H)):
        k = 0.62 + 0.38 * (y / max(1, strip0))
        row = a[y, :, :3] / 255.0
        L = (0.299 * row[:, 0] + 0.587 * row[:, 1] + 0.114 * row[:, 2])[:, None]
        vio = np.concatenate([L * 0.92, L * 0.8, L * 1.2], axis=-1)
        row = (row * 0.75 + vio * 0.25) * k
        a[y, :, :3] = np.clip(row * 255.0, 0, 255)
    # the strip under the balustrade keeps its value (the fighters' band: Desire's darks read against it, art_checks contrast); only the
    # balustrade's 2 px drop shadow
    im = kit.snap(Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA"))
    cv.im = im
    cv.px = cv.im.load()


def main() -> None:
    d = OUT / "s0"
    used = {"far": ["pl_wall_a", "pl_wall_b", "pl_vault"], "mid_far": ["pl_vault", "pl_triforium", "pl_pier", "pl_arch"],
            "mid_near": ["pl_glass_tall", "pl_glass_b", "pl_glass_c", "pl_triforium", "pl_vault", "pl_rose128", "pl_ivy", "pl_books", "pl_pier", "pl_banner_red", "pl_candelabra", "kit.ashlar"]}
    for n, fn in (("far", far), ("mid_far", mid_far), ("mid_near", mid_near)):
        cv = fn()
        cv.save(d / (n + ".png"))
        kit.record(d / (n + ".png"), "tools/r18/hall_rich.py", used[n])
    (d / "lights.json").write_text(json.dumps({"candles": mid_near.candles, "windows_world_x": hall.WINDOW_X, "window_top": hall.WINDOW_TOP,
                                               "window_sill": hall.WINDOW_SILL}), encoding="utf-8")
    sheet = Image.new("RGBA", (640, 360), c("ink"))
    for n, cx, cy in (("far", 64, 0), ("mid_far", 128, 0), ("mid_near", 256, 0)):
        im = Image.open(d / (n + ".png"))
        sheet.alpha_composite(im.crop((cx, im.height - 360, cx + 640, im.height)))
    sheet.save(ROOT / "proofs/r18/c/hall_rich_stack.png")
    print("wrote the rich Hall")


if __name__ == "__main__":
    main()
