#!/usr/bin/env python3
"""Run 17 lane B (the lead, session 4; the Build 1 critic scored the Grasp's tell 2: "a small crimson blob"): the Grasp's tell, drawn.

  python -I tools/r17b/grasp_crack.py  ->  assets/bosses/desire_r15/grasp_crack.png + grasp_crack.json, proofs/r17b/claw/<hash>_crack_4x.png

One claw's tell in the floor claw's own cell (48 x 96, the root on (24, 95) = the floor under the claw's x), so lane A draws one per claw
exactly where it draws the claw: four claws 26 px apart make one crack across the whole 104 px band (each crack is 26 px wide at full
size and meets its neighbours). Then, still in the crack, the palm's eye opens (mock-up 11: the eye in the palm is the tell), and the
fingertips break the floor; the floor claw's burst (floor_claw.png) follows.

Hand-drawn by rule (pixelfx has no floor crack; data/fx_picks.json says so): crimson-magenta and bone only (ferrum_1..4, the warm white
core, bone for the fingertips), alpha 0/255, native size.
  crack_1..5  a jagged crack growing from the middle out to 26 px, its core brightening (crimson -> salmon -> white at the middle)
  eye_1..3    the eye opens in the crack: a slit, half open, open (a white glint in a crimson iris)
  rise_1..2   three bone fingertips break the floor round the open eye (2 and 5 px out)
"""
from __future__ import annotations

import json
import subprocess
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "bosses" / "desire_r15"
CW, CH, AX, AY = 48, 96, 24, 95
DARK, CRIM, SALMON, WHITE, INK = (78, 16, 48), (224, 49, 74), (255, 122, 102), (248, 242, 224), (11, 9, 18)
MID = (154, 29, 60)
BONE, IVORY = (184, 165, 138), (244, 238, 224)
# the crack's line: row offset over the floor for each column from the middle (-13..12): a fixed jagged profile, so every frame is the same crack, longer
PROFILE = [0, 0, -1, -1, 0, 0, 1, 0, 0, -1, -1, -1, 0, 0, 0, -1, 0, 0, 1, 1, 0, 0, -1, 0, 0, 0]
FRAMES: list[tuple[str, int]] = [("crack_1", 6), ("crack_2", 6), ("crack_3", 6), ("crack_4", 6), ("crack_5", 6),
                                 ("eye_1", 3), ("eye_2", 3), ("eye_3", 4), ("rise_1", 2), ("rise_2", 2)]


def crack(im: Image.Image, half: int, heat: int) -> None:
    """The crack: `half` px each side of the middle; heat 0..3 brightens it. Pass 2 (looked at the 4x band: a 1 px line read as a scratch):
    a 2 px line (the hot core over a crimson row), a dark lip under it, a dithered crimson glow two rows up, and short side fissures."""
    px = im.load()
    for i in range(-half, half):
        x = AX + i
        y = AY - 3 + PROFILE[(i + 13) % len(PROFILE)]
        d = abs(i + 0.5) / max(1, half)  # 0 at the middle, 1 at the ends
        core = WHITE if (heat >= 3 and d < 0.3) else SALMON if (heat >= 2 and d < 0.55) else CRIM if (d < 0.85 or heat >= 1) else MID
        px[x, y] = core + (255,)
        px[x, y + 1] = (CRIM if d < 0.9 else MID) + (255,)
        px[x, y + 2] = DARK + (255,)  # its dark lip
        if heat >= 1 and d < 0.8 and (x + y) % 2 == 0:
            px[x, y - 1] = (MID if heat < 2 else CRIM) + (255,)  # the glow leaking up, dithered
        if heat >= 2 and d < 0.5 and (x + y) % 2 == 1:
            px[x, y - 2] = MID + (255,)
        if heat >= 1 and i % 7 == 3 and d < 0.9:  # a short fissure branching down-forward
            px[x + 1, y + 2] = CRIM + (255,)


def eye(im: Image.Image, opening: int) -> None:
    """The palm's eye in the crack: 0 a slit, 1 half open, 2 open with a white glint."""
    px = im.load()
    y = AY - 4
    w = 9
    for i in range(-w // 2, w // 2 + 1):
        px[AX + i, y] = INK + (255,)  # the lid line
    if opening >= 1:
        for i in range(-3, 4):
            px[AX + i, y - 1] = CRIM + (255,)
            px[AX + i, y + 1] = DARK + (255,)
        px[AX - 4, y - 1] = INK + (255,)
        px[AX + 4, y - 1] = INK + (255,)
    if opening >= 2:
        for i in range(-2, 3):
            px[AX + i, y - 2] = INK + (255,)
            px[AX + i, y] = SALMON + (255,)
        px[AX, y - 1] = WHITE + (255,)
        px[AX, y] = WHITE + (255,)


def fingertips(im: Image.Image, out: int) -> None:
    """Three bone fingertips round the eye, `out` px out of the floor, hooked toward +x, an ink outline."""
    px = im.load()
    for fx_, tall in ((-7, out), (-1, out + 1), (5, out)):
        for k in range(tall):
            y = AY - 4 - k
            x = AX + fx_ + (1 if k >= tall - 1 and tall > 2 else 0)
            for dx, c in ((-1, INK), (0, IVORY if k < tall - 1 else BONE), (1, INK)):
                if not px[x + dx, y][3] or c != INK:
                    px[x + dx, y] = c + (255,)
        px[AX + fx_ + (1 if tall > 2 else 0), AY - 4 - tall] = INK + (255,)


def main() -> int:
    cells = []
    for name, _t in FRAMES:
        im = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
        if name.startswith("crack_"):
            k = int(name[-1])
            crack(im, (3, 6, 9, 12, 13)[k - 1], (0, 1, 1, 2, 3)[k - 1])
        else:
            crack(im, 13, 3)
            if name.startswith("eye_"):
                eye(im, int(name[-1]) - 1)
            else:
                fingertips(im, (2, 5)[int(name[-1]) - 1])
                eye(im, 2)
        cells.append(im)
    sheet = Image.new("RGBA", (CW * len(cells), CH), (0, 0, 0, 0))
    frames = []
    for i, (c, (name, t)) in enumerate(zip(cells, FRAMES)):
        sheet.alpha_composite(c, (i * CW, 0))
        bb = c.getbbox()
        frames.append({"name": name, "ticks": t, "box": [bb[0] - AX, bb[1] - AY - 1, bb[2] - bb[0], AY + 1 - bb[1]]})
    sheet.save(OUT / "grasp_crack.png")
    meta = {"about": "Run 17 B (tools/r17b/grasp_crack.py): the Grasp's tell for ONE claw, in floor_claw.png's cell (48 x 96, root `anchor` = the "
                     "floor under the claw). Four claws 26 px apart make one 104 px crack. crack = crack_1..5 (6 ticks each: the crack grows to 26 px, "
                     "its core heats to white), eye = eye_1..3 (the palm's eye opens in the crack), rise = rise_1..2 (fingertips break the floor); "
                     "then floor_claw.png's burst. Total 44 ticks. Hand-drawn (pixelfx has no floor crack).",
            "sheet": "grasp_crack.png", "cell": [CW, CH], "anchor": [AX, AY], "frames": frames,
            "animations": {"crack": [0, 1, 2, 3, 4], "eye": [5, 6, 7], "rise": [8, 9]},
            "ticks_total": sum(t for _n, t in FRAMES)}
    (OUT / "grasp_crack.json").write_text(json.dumps(meta, indent=1))
    h = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    pd = ROOT / "proofs" / "r17b" / "claw"
    pd.mkdir(parents=True, exist_ok=True)
    # the proof: the tell in four claws side by side (the band, as in play), each frame on its own row, 4x, then the claw's burst
    claw = Image.open(OUT / "floor_claw.png").convert("RGBA")
    rows = len(cells) + 3
    band = Image.new("RGBA", (26 * 4 + 44, 50 * rows), (26, 21, 38, 255))
    for r in range(rows):
        src = cells[r] if r < len(cells) else claw.crop(((r - len(cells)) * CW, 0, (r - len(cells)) * CW + CW, CH))
        tile = src.crop((0, CH - 50, CW, CH))
        for k in range(4):
            band.alpha_composite(tile, (k * 26, r * 50))
    band.resize((band.width * 4, band.height * 4), Image.NEAREST).save(pd / f"{h}_crack_4x.png")
    for f in frames:
        print(f["name"], f["box"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
