"""Run 63 A (A2): hand-pixel art for the bosses, drawn by code at native size (no generation), alpha 0/255, palette colours, no gold.

python tools/r63a/a2_art.py  ->
  B2 (Rimefang, lane B):  art/bosses/r63/ice_shard_<deg>.png  (16 files, deg = 0, 22.5 .. 337.5 as 000, 022, 045 ..; 20x20, the shard's tip
                            along the angle, clockwise on screen from pointing RIGHT, pivot = the image centre; baked by RotSprite from the
                            0 degree drawing: Godot never rotates)
                          art/bosses/r63/ice_shard_form.png  (60x20: 3 frames of 20x20, a frost glint growing to a burst: the tell)
                          art/bosses/r63/pit_spikes_0.png, pit_spikes_1.png  (32x24, tileable left-right, base row on y 23)
  B3 (the Iron Procession, lane H): art/bosses/r63/shock_crest_<0..5>.png and shock_crest2_<0..5>.png (28x28, facing RIGHT, the floor = the
                          bottom row, the leading edge at the right; crest2 = the second ring, a step darker); every frame 1-4 covers the
                          live rect (the front 16 px x 20 px)
  proofs/r63/a/a2_sheet_4x.png: all of it at 4x
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/boss_art"))
from rotsprite import rotsprite  # noqa: E402

OUT = ROOT / "art/bosses/r63"


def c(h: str) -> tuple[int, int, int, int]:
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


INK = c("0b0912")
NIGHT = c("1a1526")
DUSK = c("2e2742")
ICE = [c("2e4a7a"), c("6a9ae0"), c("b5d0ff"), c("f0f6ff")]  # dark -> white
CRIM = [c("4e1030"), c("9a1d3c"), c("e0314a"), c("ff7a66")]  # ferrum: the danger ramp
ASH = [c("3b221f"), c("6b4230"), c("9c6a42"), c("b8a58a")]


# ------------------------------------------------------------------ the ice shard
def shard0() -> Image.Image:
    """The shard pointing RIGHT in a 20x20 square: a long faceted crystal, the tip at x 18, the tail at x 3, its middle on row 10."""
    im = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    px = im.load()
    half = {3: 1, 4: 1, 5: 2, 6: 2, 7: 2, 8: 3, 9: 3, 10: 3, 11: 3, 12: 3, 13: 2, 14: 2, 15: 2, 16: 1, 17: 1, 18: 0}
    cy = 10
    body = set()
    for x, h in half.items():
        for y in range(cy - h, cy + h + 1):
            body.add((x, y))
    for (x, y) in body:
        if y < cy:
            px[x, y] = ICE[2]
        elif y == cy:
            px[x, y] = ICE[1]
        else:
            px[x, y] = ICE[0]
    for x in range(6, 17):  # the bright ridge on the upper facet
        if (x, cy - 1) in body:
            px[x, cy - 1] = ICE[3]
    px[18, cy] = CRIM[2]  # the tip: the danger read (B's tell carries the rest)
    px[17, cy] = ICE[3]
    for (x, y) in list(body):  # 1 px ink outline round the body
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in body and 0 <= q[0] < 20 and 0 <= q[1] < 20 and px[q][3] == 0:
                px[q] = INK
    return im


def shards() -> list[tuple[str, Image.Image]]:
    base = shard0()
    out = []
    for i in range(16):
        deg = i * 22.5
        im = base if i == 0 else rotsprite(base, deg)
        out.append((f"ice_shard_{int(round(deg * 10)) // 10:03d}.png", im))
    return out


def form() -> Image.Image:
    im = Image.new("RGBA", (60, 20), (0, 0, 0, 0))
    px = im.load()
    for f, arm in enumerate((2, 4, 7)):
        cx, cy = f * 20 + 10, 10
        for k in range(1, arm + 1):
            col = ICE[3] if k <= arm // 2 + 1 else ICE[2]
            for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k)):
                px[cx + dx, cy + dy] = col
        if f >= 1:  # the diagonal sparks
            d = 2 if f == 1 else 3
            for dx, dy in ((d, d), (-d, d), (d, -d), (-d, -d)):
                px[cx + dx, cy + dy] = ICE[1]
        px[cx, cy] = ICE[3]
        if f == 2:  # the crystal seed at the middle, ringed
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if (dx, dy) != (0, 0):
                        px[cx + dx, cy + dy] = ICE[2]
            px[cx, cy] = CRIM[3]
    return im


# ------------------------------------------------------------------ the pit's ice spikes
def spikes(var: int) -> Image.Image:
    im = Image.new("RGBA", (32, 24), (0, 0, 0, 0))
    px = im.load()
    # (centre x, height, half width at the base): spikes of several heights; v1 shifted so two tiles side by side do not read as a repeat
    sets = [[(3, 15, 3), (10, 21, 3), (17, 12, 2), (24, 18, 3), (30, 10, 2)],
            [(2, 11, 2), (8, 17, 3), (15, 22, 3), (22, 13, 2), (28, 19, 3)]]
    for cx, h, hw in sets[var]:
        top = 23 - h
        for y in range(top, 21):
            t = (y - top) / max(1, (20 - top))
            w = max(0, round(hw * t))
            for x in range(cx - w, cx + w + 1):
                xx = x % 32
                if x == cx - w and w > 0:
                    col = ICE[3]  # the lit left edge
                elif x < cx:
                    col = ICE[2]  # the lit face
                elif x == cx:
                    col = ICE[3] if y < top + (h // 2) else ICE[1]  # the ridge, bright up high
                elif x == cx + w and w > 0:
                    col = INK if y > top + 3 else ICE[0]  # the shadowed right edge
                else:
                    col = ICE[1] if (x + y) % 3 else ICE[0]  # the shadowed face, a little frost grain
                if y < top + 2:
                    col = ICE[3]
                px[xx, y] = col
        px[cx % 32, top] = CRIM[2]  # the tip: danger
        if top + 1 < 21:
            px[cx % 32, top + 1] = CRIM[3]
    for x in range(32):  # the base: rubble ice, dark, continuous across the tile edge (tileable)
        px[x, 21] = ICE[0] if (x + var) % 3 else ICE[1]
        px[x, 22] = DUSK
        px[x, 23] = INK
    out = im.copy()
    po = out.load()
    for y in range(24):  # 1 px ink outline round the spikes (wrapping left-right so the tile joins)
        for x in range(32):
            if px[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = (x + dx) % 32, y + dy
                if 0 <= yy < 24 and px[xx, yy][3] and px[xx, yy] not in (INK, DUSK):
                    po[x, y] = INK
                    break
    return out


# ------------------------------------------------------------------ the Procession's shockwave crest
CREST_H = [10, 22, 24, 22, 18, 10]  # the crest's height per frame (frames 1-4 >= 20: the live rect)
CREST_H_BIG = [14, 32, 38, 34, 26, 14]  # GG: "needs to look better and be bigger": the same crest on a 44 x 44 canvas


def crest(f: int, second: bool, big: bool = False) -> Image.Image:
    """A ground wave seen from the side, running RIGHT: churned earth heaped into a crest that curls forward over its own front, a
    crimson-magenta energy line along the top (hottest at the curl), the front face lit, rocks flung up behind it."""
    S = 44 if big else 28
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    px = im.load()
    h = (CREST_H_BIG if big else CREST_H)[f]
    fade = f >= 5
    step = 1 if second else 0
    peak = S - 6  # the crest's x; the curl hangs over the next 3; the front face drops at the last 4 (the live rect: the front 16 px)
    tops: dict[int, int] = {}
    for x in range(S):
        if x <= peak:
            prof = h * (0.25 + 0.75 * (x / peak) ** 1.4) if x >= 2 else h * 0.18
        else:
            prof = h * (1.0 - (x - peak) / 6.0 * 0.9)
        # a ragged top: clods of earth (whole pixels, fixed per frame)
        prof += (1 if (x * 7 + f * 3) % 5 == 0 else 0) - (1 if (x * 3 + f) % 7 == 0 else 0)
        tops[x] = max(0, S - 1 - int(round(prof)))
    for x in range(S):
        top = tops[x]
        for y in range(top, S):
            if fade and (x + y) % 2:
                continue  # the last frame: an ordered-dither thinning (alpha stays 0 / 255)
            d = y - top
            if d == 0:
                col = CRIM[3 - step] if x >= peak - 6 else CRIM[2 - step]
            elif d == 1:
                col = CRIM[2 - step] if x >= peak - 10 else CRIM[1]
            elif x >= peak + 1 and d <= 4:
                col = CRIM[1] if not second else CRIM[0]  # the lit front face
            elif (x * 5 + y * 3 + f) % 9 == 0:
                col = ASH[2]  # a stone in the heap
            elif d <= 4:
                col = ASH[1] if not second else ASH[0]
            else:
                col = ASH[0] if (x + y) % 4 else INK
            px[x, y] = col
    # the curl: the crest's lip hangs 3 px forward over the front, one row down, hot
    tp = tops[peak]
    for i, dx in enumerate((1, 2, 3)):
        x, y = peak + dx, tp + 1 + (1 if i == 2 else 0)
        if 0 <= x < S and 0 <= y < S and not fade:
            px[x, y] = CRIM[3 - step]
    # rocks flung up behind the crest (2 px clods and single grains), drifting back as the frames run
    for k in range(5 if not fade else 2):
        rx = peak - 6 - ((k * 5 + f * 4) % 16)
        ry = tops[max(0, min(S - 1, rx))] - 2 - ((k * 3 + f * 2) % max(2, h // 3))
        for dx, dy in (((0, 0), (1, 0), (0, 1), (1, 1)) if k % 2 == 0 else ((0, 0),)):
            x, y = rx + dx, ry + dy
            if 0 <= x < S and 0 <= y < S and px[x, y][3] == 0:
                px[x, y] = ASH[2] if not second else ASH[1]
    return im


def band(f: int, second: bool) -> Image.Image:
    """The ring's BODY between the landing and the crest (the lead: "a drawn body between the crests if they still read as boxes"): a low
    heap of churned earth, 16 px wide and TILEABLE left-right (its top's clods repeat every 16 px), 8-12 px tall on a 28 px canvas (the floor =
    the bottom row), a dimmer crimson line on top than the crest's, grit flung above; 3 frames that shift the clods 5 px (a rolling wake).
    second = ring 2, a step darker."""
    im = Image.new("RGBA", (16, 28), (0, 0, 0, 0))
    px = im.load()
    step = 1 if second else 0
    for x in range(16):
        xx = (x + f * 5) % 16
        hgt = 9 + (2 if xx in (2, 3, 9, 10, 11) else 0) - (2 if xx in (6, 14) else 0) + (1 if xx == 12 else 0)
        top = 27 - hgt
        for y in range(top, 28):
            dd = y - top
            if dd == 0:
                col = CRIM[2 - step] if xx % 5 else CRIM[3 - step]
            elif dd == 1:
                col = CRIM[1] if not second else CRIM[0]
            elif (xx * 5 + y * 3) % 9 == 0:
                col = ASH[2]
            elif dd <= 4:
                col = ASH[1] if not second else ASH[0]
            else:
                col = ASH[0] if (xx + y) % 4 else INK
            px[x, y] = col
    for k in range(3):  # grit above the heap
        gx, gy = (k * 6 + f * 5 + 1) % 16, 27 - 13 - ((k * 3 + f) % 4)
        px[gx, gy] = ASH[2] if not second else ASH[1]
    return im


# ------------------------------------------------------------------ the Procession's ram: the charge mark (instead of a flat slab)
GOLDR = [c("8a4410"), c("e08a14"), c("ffc934"), c("fff08a")]  # ichor: gold is the parry's colour, and the ram's END is a parry window


def ram_streak(f: int, gold: bool) -> Image.Image:
    """32x48, the machine's charge seen from the side, running RIGHT (flip for left): speed streaks of varied length trailing behind a
    chevron front, a few sparks; 4 frames that slide the streaks back 3 px a frame (a loop). Crimson-magenta (the tell) or gold (the end:
    the parry window). Ink edges, alpha 0/255; the hit test stays H's polygon."""
    im = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
    px = im.load()
    ramp = GOLDR if gold else CRIM
    # the chevron front (x 24-31): two stacked arrow heads pointing right
    for cy in (14, 33):
        for k in range(8):
            for t in range(2):
                for x, y in ((24 + k - t, cy - 8 + k), (24 + k - t, cy + 8 - k)):
                    if 0 <= x < 32 and 0 <= y < 48:
                        px[x, y] = ramp[3] if t == 0 else ramp[2]
    # streaks behind: rows every 3 px, lengths varying, sliding left with the frame
    for row in range(3, 46, 3):
        ln = 6 + (row * 7) % 13
        x1 = 22 - ((row * 5 + f * 3) % 6)
        x0 = max(0, x1 - ln)
        for x in range(x0, x1 + 1):
            px[x, row] = ramp[2] if x > x1 - 4 else ramp[1]
        if x1 + 1 < 32:
            px[x1 + 1, row] = ramp[3]
    # sparks
    for k in range(4):
        sx, sy = (5 + k * 7 + f * 2) % 22, (7 + k * 11 + f * 5) % 46
        px[sx, sy] = ramp[3]
    # ink edge round everything drawn
    out = im.copy()
    po = out.load()
    for y in range(48):
        for x in range(32):
            if px[x, y][3]:
                continue
            if any(0 <= x + dx < 32 and 0 <= y + dy < 48 and px[x + dx, y + dy][3] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                po[x, y] = INK
    return out


def check(im: Image.Image, name: str) -> None:
    assert set(im.getchannel("A").tobytes()) <= {0, 255}, name
    if "gold" in name:
        return  # the ram's END mark is the parry window: gold by design (the locked row: gold = the end of every ram)
    cols = {px[:3] for px in im.getdata() if px[3]}
    assert (255, 201, 52) not in cols and (255, 240, 138) not in cols, name


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    made: list[tuple[str, Image.Image]] = []
    made += shards()
    made.append(("ice_shard_form.png", form()))
    made += [(f"pit_spikes_{v}.png", spikes(v)) for v in (0, 1)]
    for second in (False, True):
        for f in range(6):
            made.append((f"shock_crest{'2' if second else ''}_{f}.png", crest(f, second)))
    for gold in (False, True):
        for f in range(4):
            made.append((f"ram_streak{'_gold' if gold else ''}_{f}.png", ram_streak(f, gold)))
    for second in (False, True):
        for f in range(3):
            made.append((f"shock_band{'2' if second else ''}_{f}.png", band(f, second)))
    for second in (False, True):  # GG's "bigger": the same crest at 44 x 44 (frames 1-3 crest 32-38 px tall)
        for f in range(6):
            made.append((f"shock_crest_big{'2' if second else ''}_{f}.png", crest(f, second, True)))
    for n, im in made:
        check(im, n)
        im.save(OUT / n)
    # the sheet: shards in a row, the form, the spikes tiled 4 wide, the crests in a row each ring
    sheet = Image.new("RGBA", (16 * 22, 20 + 24 + 28 * 2 + 40 + 52), c("1a1526"))
    for k in range(8):
        sheet.alpha_composite(made[31 + k][1], (k * 36, 112))
    # the body tiled 5 times behind a crest, ring 1 then ring 2 (frame 0)
    for r, (bi, ci) in enumerate(((39, 21), (42, 27))):
        for k in range(5):
            sheet.alpha_composite(made[bi][1], (200 + k * 16, 50 + r * 30))
        sheet.alpha_composite(made[ci][1], (200 + 5 * 16 - 6, 50 + r * 30))
    for i in range(16):
        sheet.alpha_composite(made[i][1], (i * 22, 0))
    sheet.alpha_composite(made[16][1], (0, 22))
    for k in range(4):
        sheet.alpha_composite(made[17 + (k % 2)][1], (70 + k * 32, 22))
    for f in range(6):
        sheet.alpha_composite(made[19 + f][1], (f * 30, 50))
        sheet.alpha_composite(made[25 + f][1], (f * 30, 80))
    sheet.convert("RGB").resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(ROOT / "proofs/r63/a/a2_sheet_4x.png")
    print("wrote", len(made), "files to", OUT)


if __name__ == "__main__":
    main()
