#!/usr/bin/env python3
"""r7_a2_clips: the hand sockets and blade angles of the session 2 sword clips (Run 07 lane A, A2), in one table.

    python -I tools/pixellab/r7_a2_clips.py [clip ...]     # writes the `manual` entries into recipes/r7_sword_plan.json, then runs sword_socket.py on them

A hand is [x, y] (the fist in cell px, read off the 3x contact sheet) or "R": the rightmost opaque pixels of the drawing (an arm stretched forward: the fist is its tip, the grip sits 2 px inside).
Angles: 0 = forward, clockwise on screen, 90 = down (the sword layer's 11.25 degree steps). Order after a re-assembly: assemble.py <recipe>, this file, r7_timing.py, arc_follow.py.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
PLAN = ROOT / "tools" / "pixellab" / "recipes" / "r7_sword_plan.json"
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
CLIPS = ROOT / "data" / "anim" / "hero_pl"

# clip -> startup, active (only the base clip of a move: the version clips share them), hands, angles
TABLE: dict[str, dict] = {
    "sword_hit2": dict(startup=4, active=3,
                       hands=[[36, 43], [57, 43], "R", "R", "R", "R", [68, 31], [54, 39], [40, 42]],
                       angles=[140.0, 56.25, 337.5, 315.0, 292.5, 270.0, 300.0, 337.5, 56.25]),
    "sword_hit2_run": dict(hands=[[29, 40], [55, 33], "R", "R", "R", "R", [60, 35], [55, 38], [50, 41]],
                           angles=[140.0, 56.25, 337.5, 315.0, 292.5, 270.0, 300.0, 337.5, 33.75]),
    "sword_hit3": dict(startup=9, active=3,
                       hands=[[38, 18], [36, 17], [76, 44], "R", "R", "R", "R", [64, 41], [44, 42], [46, 44]],
                       angles=[236.25, 258.75, 315.0, 0.0, 22.5, 45.0, 56.25, 67.5, 78.75, 78.75]),
    # pogo / slam (the down-air): fist up, the dive with the blade straight down below the feet, the body curling to fall (the hands of the curled drawings are read off the sheet)
    "sword_down_down": dict(hands=[[20, 24], [18, 27], [33, 49], [33, 49], [43, 57], [45, 60], [44, 57]],
                            angles=[270.0, 326.25, 90.0, 90.0, 78.75, 67.5, 56.25]),
    # hit 3 while running (momentum is kept now): the running hit 1 take drawn at the heavy hit's holds, the fists as sword_hit1_run (same canvas, same alignment)
    "sword_hit3_run": dict(hands=[[19, 15], [10, 11], [37, 23], [38, 23], [38, 23], [38, 23], [38, 22], [34, 25], [33, 28], [29, 31]],
                           angles=[236.25, 213.75, 315.0, 0.0, 22.5, 45.0, 56.25, 67.5, 78.75, 78.75]),
    # the non-aimed pogo is the same drawings (r6_a4: an aimed twin has exactly the drawings and holds of its base clip)
    "sword_down": dict(hands=[[20, 24], [18, 27], [33, 49], [33, 49], [43, 57], [45, 60], [44, 57]],
                       angles=[270.0, 326.25, 90.0, 90.0, 78.75, 67.5, 56.25]),
    # hit 2 aimed up-forward: the same drawings (the arm already points up-forward), the blade 20 degrees higher at the end of the swing and never past straight up
    "sword_hit2_upfwd": dict(hands=[[36, 43], [57, 43], "R", "R", "R", "R", [68, 31], [54, 39], [40, 42]],
                             angles=[140.0, 56.25, 315.0, 303.75, 292.5, 292.5, 315.0, 337.5, 56.25]),
    # the up slash in the air: crouch, arm forward, arm straight up (the blade sweeps up and holds), the recovery drawings keep the arm up
    "sword_up_air": dict(hands=[[17, 57], [45, 41], [36, 22], [36, 22], [36, 22], [37, 22], [40, 26]],
                         angles=[135.0, 0.0, 303.75, 270.0, 281.25, 315.0, 337.5]),
    # aimed down-forward in the air: the arm points 45 degrees down on its own drawing
    "sword_air_downfwd": dict(hands=[[32, 10], [27, 12], "R", "R", "R", "R", [54, 24], [49, 23]],
                              angles=[236.25, 213.75, 337.5, 22.5, 45.0, 56.25, 56.25, 67.5]),
    # aimed up-forward in the air: the arm points 45 degrees up on its own drawings, the blade swings over the top to 45 degrees up and holds there
    "sword_air_upfwd": dict(hands=[[32, 10], [32, 10], "R", "R", "R", "R", [44, 24], [41, 25]],
                            angles=[236.25, 213.75, 270.0, 315.0, 315.0, 337.5, 0.0, 22.5]),
    # dash slash: the running hit 1 drawings (windup, arm forward, follow, recover) with the same fists as sword_hit1_run (same canvas, same alignment)
    "dash_slash": dict(hands=[[19, 15], [38, 23], [38, 22], [29, 31]], angles=[236.25, 0.0, 11.25, 56.25]),
    # parry: raise, guard, deflect, riposte ready, lower (one take, the lowering is the raise played back)
    "parry_ferrum": dict(hands=[[43, 33], [41, 23], [41, 23], [41, 24], [41, 24], [41, 23], [43, 33]],
                         angles=[11.25, 326.25, 292.5, 326.25, 258.75, 303.75, 22.5]),
}


def rightmost(clip: str, i: int) -> list[int]:
    info = json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
    cw = info["cell"][0]
    strip = np.array(Image.open(STRIPS / f"{clip}.png").convert("RGBA"))
    cell = strip[:, i * cw:(i + 1) * cw]
    ys, xs = np.where(cell[..., 3] > 127)
    xm = int(xs.max())
    sel = xs >= xm - 1
    return [xm - 2, int(round(float(ys[sel].mean())))]


def main() -> int:
    plan = json.loads(PLAN.read_text(encoding="utf-8"))
    names = sys.argv[1:] or list(TABLE)
    for clip in names:
        t = TABLE[clip]
        hands = [rightmost(clip, i) if h == "R" else h for i, h in enumerate(t["hands"])]
        ent = plan["clips"].setdefault(clip, {})
        for k in ("startup", "active"):
            if k in t:
                ent[k] = t[k]
        ent["manual"] = {"about": "Run 07 A session 2: a new full-body take drawing with an empty hand (the fist read off the 3x sheet or the rightmost pixels of a stretched arm), the blade angle of the swing", "hands": hands,
                         "angles": t["angles"], "front": [True] * len(hands)}
        plan["clips"][clip] = ent
        print(clip, hands)
    PLAN.write_text(json.dumps(plan, indent=1), encoding="utf-8")
    subprocess.run([sys.executable, "-I", str(ROOT / "tools" / "pixellab" / "sword_socket.py")] + names, check=True)
    subprocess.run([sys.executable, "-I", str(ROOT / "tools" / "pixellab" / "sword_socket.py"), "--sheet"] + names, check=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
