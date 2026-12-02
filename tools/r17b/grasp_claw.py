#!/usr/bin/env python3
"""Run 17 lane B: the Grasp's floor claw redrawn to lane A's Run 17 hazard (hall_r17: `grasp_claw` 26 x 40 px, five in a row 26 px apart; burst
6 ticks in 3 drawings, stand 24, sink 6), from mock-up 11 (a bone hand rising from a crimson crack, an eye open in its palm).

  python -I tools/r17b/grasp_claw.py   ->  assets/bosses/desire_r15/floor_claw.png + floor_claw.json (same names and cell as Run 16, so
                                           game/bosses/desire_burst.gd draws it unchanged), proofs/r17b/claw/<hash>_claw_4x.png

Sources (PixelLab, docs/pixellab_log_r17_b.md calls 7-8): claw22 (the key: the hand up, the crack, a crimson wisp) and its flex chain
clawflex_1, _2. Each drawing is snapped to art/palette.json, alpha 0/255, then given a 1 px crimson rim outside its outline (danger is
crimson, never gold). The burst and the sink show the hand coming out of / going back into the crack: the floor line clips it, the crack
stays on the floor (a hand rising out of stone is a reveal, the rest of each drawing is its own PixelLab pose).
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r15"))
import desire_build as b  # noqa: E402

RAW = ROOT / "assets" / "wip" / "desire_r17" / "raw"
OUT = ROOT / "assets" / "bosses" / "desire_r15"
CW, CH = 48, 96
AX, AY = 24, 95
RIM = (224, 49, 74)
FLOOR_ROWS = 8  # the crack and its shadow: the bottom rows of the source (rows 37-44 of every source), always on the floor
# name, source, px of hand shown over the floor (None = all), ticks
POSES = [("burst_a", "claw22", 12, 2), ("burst_b", "clawflex_1", 26, 2), ("open", "claw22", None, 6), ("flex_a", "clawflex_1", None, 6),
         ("flex_b", "clawflex_2", None, 6), ("sink_a", "clawflex_2", 24, 3), ("sink_b", "clawflex_1", 10, 3)]


def rim(im: Image.Image) -> Image.Image:
    out = im.copy()
    src, dst = im.load(), out.load()
    for y in range(im.height):
        for x in range(im.width):
            if src[x, y][3]:
                continue
            if any(0 <= x + dx < im.width and 0 <= y + dy < im.height and src[x + dx, y + dy][3] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                if y < im.height - FLOOR_ROWS:  # no rim along the floor
                    dst[x, y] = RIM + (255,)
    return out


def pose(src: str, shown: int | None, pal: list) -> Image.Image:
    im = b.clean(Image.open(RAW / f"{src}.png"), pal)
    bb = im.getbbox()
    floor = im.crop((0, bb[3] - FLOOR_ROWS, im.width, bb[3]))
    hand = im.crop((0, 0, im.width, bb[3] - FLOOR_ROWS))
    # the crimson wisp beside the wrist is cut to the bone's own columns: the drawing is exactly as wide as its hazard (26 px with the rim)
    hp = hand.load()
    reds = {(78, 16, 48), (154, 29, 60), (224, 49, 74), (255, 122, 102), (122, 63, 72), (90, 30, 46)}
    bones = {(184, 165, 138), (217, 203, 176), (156, 106, 66), (244, 238, 224), (248, 242, 224)}
    bone_x = sorted(x for y in range(hand.height) for x in range(hand.width) if hp[x, y][3] and hp[x, y][:3] in bones)
    x0, x1 = bone_x[0] - 1, bone_x[-1] + 1  # the bone and its ink outline
    for y in range(hand.height):
        for x in range(hand.width):
            if hp[x, y][3] and not (x0 <= x <= x1):
                hp[x, y] = (0, 0, 0, 0)
    cell = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    hb = hand.getbbox()
    full = hb[3] - hb[1]
    show = full if shown is None else min(shown, full)
    part = hand.crop((0, hb[1], hand.width, hb[1] + show))
    ox = AX - im.width // 2
    cell.alpha_composite(part, (ox, AY + 1 - FLOOR_ROWS - show))
    cell = rim(cell)
    cell.alpha_composite(floor, (ox, AY + 1 - FLOOR_ROWS))
    return cell


def main() -> int:
    pal = b.palette()
    sheet = Image.new("RGBA", (CW * len(POSES), CH), (0, 0, 0, 0))
    frames = []
    for i, (name, src, shown, ticks) in enumerate(POSES):
        c = pose(src, shown, pal)
        sheet.alpha_composite(c, (i * CW, 0))
        hb = c.crop((0, 0, CW, AY + 1 - FLOOR_ROWS)).getbbox()  # the hand and its rim, without the crack on the floor
        frames.append({"name": name, "ticks": ticks, "box": [hb[0] - AX, hb[1] - AY - 1, hb[2] - hb[0], AY + 1 - hb[1]]})
    sheet.save(OUT / "floor_claw.png")
    meta = {"about": "Run 17 B (tools/r17b/grasp_claw.py): the Grasp's floor claw, a bone hand with an eye in its palm rising from a crimson crack (mock-up 11), "
                     "7 drawings; the root sits on `anchor` (the floor). burst = burst_a, burst_b; it stands on open, flex_a, flex_b (loop); it goes with sink_a, "
                     "sink_b. `box` = each drawing's hand (with its rim) from the anchor; the crack lies on the floor outside it.",
            "sheet": "floor_claw.png", "cell": [CW, CH], "anchor": [AX, AY], "frames": frames,
            "animations": {"burst": [0, 1], "stand": [2, 3, 4, 3], "sink": [5, 6]},
            "max_height_px": max(f["box"][3] for f in frames)}
    (OUT / "floor_claw.json").write_text(json.dumps(meta, indent=1))
    h = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    pd = ROOT / "proofs" / "r17b" / "claw"
    pd.mkdir(parents=True, exist_ok=True)
    big = Image.new("RGBA", sheet.size, (26, 21, 38, 255))
    big.alpha_composite(sheet)
    big.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(pd / f"{h}_claw_4x.png")
    for f in frames:
        print(f["name"], f["box"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
