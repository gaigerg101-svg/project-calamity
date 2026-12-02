#!/usr/bin/env python3
"""arc_on_body: one still that shows what the game draws on the blow ticks of the session 2 moves, without running the game (Run 07 lane A).

    python -I tools/pixellab/arc_on_body.py proofs/r7/a/a2_arc_on_body.png

Per row: the move's clip, and ticks contact-1 .. contact+2. Each tile = the body drawing of that tick on a 160x120 stage (feet at the stage anchor), the sword layer on its hand socket, and the baked arc
frame of that tick (the sheet of the arc the move spawns on the smear tick, its pivot on the chest socket (8, -28) from the feet, as MoveRunner spawns it) drawn BEHIND the body (z_index -1, as the game does; --over draws it over), 2x, tick + blade angle printed.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sword_socket as ss  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent.parent
CLIPS = ROOT / "data" / "anim" / "hero_pl"
ARCS = ROOT / "assets" / "approved" / "fx" / "arc_r7"
ATT = ROOT / "data" / "attacks"
CHEST = (8, -28)
CELL = 160
OVER = "--over" in sys.argv  # the old composite (arc over the body)
ROWS = [  # (label, clip, attack, arc id)
    ("hit 2 standing", "sword_hit2", "ferrum_slash_2_pl", "arc_r7_sword_hit2"),
    ("hit 2 running", "sword_hit2_run", "ferrum_slash_2_pl", "arc_r7_sword_hit2_run"),
    ("hit 2 aimed up-forward", "sword_hit2_upfwd", "ferrum_slash_2_pl", "arc_r7_sword_hit2_upfwd"),
    ("hit 3 heavy", "sword_hit3", "ferrum_slash_3_pl", "arc_r7_sword_hit3"),
    ("hit 3 running (full speed)", "sword_hit3_run", "ferrum_slash_3_pl", "arc_r7_sword_hit3_run"),
    ("air up slash", "sword_up_air", "ferrum_up_slash_pl", "arc_r7_sword_up_air"),
    ("air aimed down-forward", "sword_air_downfwd", "ferrum_air_slash_pl", "arc_r7_sword_air_downfwd"),
    ("air aimed up-forward", "sword_air_upfwd", "ferrum_air_slash_pl", "arc_r7_sword_air_upfwd"),
]


def tile(clip: str, attack: str, arc: str, tick: int, k: int = 2) -> Image.Image:
    info = json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
    cw, ch = info["cell"]
    ax, ay = info["anchor"]
    holds = info["holds"]
    dmap = [i for i, h in enumerate(holds) for _ in range(h)]
    di = dmap[min(tick, len(dmap) - 1)]
    strip = np.array(Image.open(ROOT / "assets" / "approved" / "hero_pl" / f"{clip}.png").convert("RGBA"))
    cell = strip[:, di * cw:(di + 1) * cw]
    sw = {s["frame"]: s for s in info["sword"]}[di]
    W, H = 200, 150
    ox, oy = 80, 100                      # the feet on the stage
    stage = np.zeros((H, W, 4), np.uint8)
    body = np.zeros((H, W, 4), np.uint8)  # Run 07 A (s3): the game draws the arc BEHIND the body (z_index -1 in /World/Effects), so the body layer goes on top
    comp_cell = ss.compose(np.pad(cell, ((0, 0), (0, 0), (0, 0))), dict(sw))
    # the sword may leave the cell: compose on a padded cell
    pad = 64
    big = np.zeros((ch + 2 * pad, cw + 2 * pad, 4), np.uint8)
    big[pad:pad + ch, pad:pad + cw] = cell
    e2 = dict(sw)
    e2["x"] = int(sw["x"]) + pad
    e2["y"] = int(sw["y"]) + pad
    big = ss.compose(big, e2)
    for y in range(big.shape[0]):
        for x in range(big.shape[1]):
            if big[y, x, 3] == 255:
                sx, sy = x - pad - ax + ox, y - pad - ay + oy
                if 0 <= sx < W and 0 <= sy < H:
                    body[sy, sx] = big[y, x]
    t = (ATT / f"{attack}.tres").read_text(encoding="utf-8")
    startup = int(re.search(r"^startup_f = (\d+)$", t, re.M).group(1))
    arc_f = startup - 1
    sheet_f = tick - arc_f
    if sheet_f >= 0 and (ARCS / f"{arc}.png").exists():
        sh = np.array(Image.open(ARCS / f"{arc}.png").convert("RGBA"))
        n = sh.shape[1] // CELL
        cat = json.loads((ROOT / "data" / "fx_catalog_r7a.json").read_text(encoding="utf-8"))[arc]
        px, py = cat["pivot"]
        f = sh[:, min(sheet_f, n - 1) * CELL:(min(sheet_f, n - 1) + 1) * CELL]
        for y in range(CELL):
            for x in range(CELL):
                if f[y, x, 3] > 0:
                    sx, sy = x - px + CHEST[0] + ox, y - py + CHEST[1] + oy
                    if 0 <= sx < W and 0 <= sy < H:
                        stage[sy, sx] = f[y, x]
    if not OVER:
        m = body[:, :, 3] == 255
        stage[m] = body[m]
    else:
        m = stage[:, :, 3] == 0
        stage[m] = body[m]
    im = Image.fromarray(stage, "RGBA").resize((W * k, H * k), Image.NEAREST)
    bg = Image.new("RGBA", im.size, (58, 66, 88, 255))
    bg.alpha_composite(im)
    d = ImageDraw.Draw(bg)
    d.text((4, 2), f"tick {tick + 1}  drawing d{di}  blade {sw['angle']:.0f}", fill=(255, 235, 120))
    return bg.convert("RGB")


def main() -> int:
    out = Path([a for a in sys.argv[1:] if not a.startswith("--")][0])
    k = 2
    tiles: list[list[Image.Image]] = []
    labels: list[str] = []
    for label, clip, attack, arc in ROWS:
        t = (ATT / f"{attack}.tres").read_text(encoding="utf-8")
        startup = int(re.search(r"^startup_f = (\d+)$", t, re.M).group(1))
        tiles.append([tile(clip, attack, arc, startup + j, k) for j in (-1, 0, 1, 2)])
        labels.append(f"{label}  ({clip}, arc {arc}; the blow lands on tick {startup + 1})")
    w, h = tiles[0][0].size
    sheet = Image.new("RGB", (4 * w, len(tiles) * (h + 14)), (30, 34, 48))
    d = ImageDraw.Draw(sheet)
    for r, (row, lab) in enumerate(zip(tiles, labels)):
        d.text((4, r * (h + 14) + 1), lab, fill=(200, 220, 255))
        for c, im in enumerate(row):
            sheet.paste(im, (c * w, r * (h + 14) + 14))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
