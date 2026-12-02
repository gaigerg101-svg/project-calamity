"""Run 49 R: the ball. roll / roll_red / roll_gold (+ roll_land: the impact squash) -> assets/bosses/rimefang_r49/.

  tell     frames 0-7   Run 46's own curl-in drawings (the model's; 40 ticks first meeting): the curl needs a multi-segment spine the rig does not have yet
  spin     frames 8-29  the curled ball (Run 46 roll frame 8, ONE drawing) cut into head / tail / spike shell / core (tools/r49r/parts_ball.json): the hub turns at a
                        constant speed (22 drawings of 2-3 ticks = one turn = 52 ticks), the head, the tail and the shell lag and wobble on their own (+-4 / 9 / 3 degrees,
                        2 / 1 / 2 cycles a turn), the lowest pixel is put on the ground line every drawing (a spiked ball bobs a little as it rolls)
  recover  frames 30-37 the curl-in drawings PLAYED BACKWARDS (7 -> 0): same drawings, no new texture, and frame 7 is the ball the spin ends on
Events tell_end 8, strike_on 8, strike_off 30, recover_end 37, "hold" [8, 29] (the loop the fight repeats), tempo first [40, 52, 30] learned [26, 52, 30].
  roll_land: 3 drawings (ground-anchored squash 0.80 x 1.14, 0.90 x 1.07, then 1.0), 2 ticks each: F draws it on an impact.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake  # noqa: E402

ROOT = bake.ROOT
sys.path.insert(0, str(ROOT / "tools/r46a"))
import make_clip as M  # noqa: E402

OUT = ROOT / ("work49r/ball_out" if "--preview" in sys.argv else "assets/bosses/rimefang_r49")
SPIN_HOLDS = [2, 2, 3] * 7 + [3]  # 52 ticks, 22 drawings, never three alike; the angle of each drawing follows its START tick, so the speed stays constant
N = len(SPIN_HOLDS)
GROUND_Y = 146


def ground(a: np.ndarray, g: int = GROUND_Y) -> np.ndarray:
    ys = np.where(a[..., 3] > 0)[0]
    if not len(ys):
        return a
    s = g - int(ys.max())
    b = np.roll(a, s, axis=0)
    if s > 0:
        b[:s] = 0
    elif s < 0:
        b[s:] = 0
    return b


def spin_pose(k: int) -> dict:
    th = 360.0 * sum(SPIN_HOLDS[:k]) / sum(SPIN_HOLDS)
    r = math.radians(th)
    return {"hub": {"rot": th}, "spikes": {"rot": 3.0 * math.sin(2 * r + 0.6)}, "tail": {"rot": 12.0 * math.sin(r + 1.3)}, "head": {"rot": 6.0 * math.sin(r + 2.4)},
            "__root": {"dx": 0, "dy": 0, "pivot": [133.6, 93.0]}}


def main() -> None:
    rig = bake.Rig(ROOT / "tools/r49r/rig_ball")
    old = np.array(Image.open(ROOT / "assets/bosses/rimefang_r46/roll.png").convert("RGBA"))
    cell = lambda i: old[:, i * 256:(i + 1) * 256]  # noqa: E731
    spin = [ground(rig.render(spin_pose(k))) for k in range(N)]
    # the seam: spin drawing 0 is the source drawing itself (= Run 46's roll frame 8): the tell's last drawing is frame 7, continuous
    frames = [cell(i) for i in range(8)] + spin + [cell(i) for i in range(7, -1, -1)]
    holds = [5, 4, 5, 5, 4, 5, 4, 5] + SPIN_HOLDS + [5, 4, 3, 4, 5, 4, 3, 2]  # every hold <= 5 (the meter); the tell totals 37, the brain time-warps it to the table's tell
    assert len(frames) == 8 + N + 8 and sum(holds[:8]) == 37 and sum(holds[8:8 + N]) == 52 and sum(holds[8 + N:]) == 30
    strip = np.concatenate(frames, axis=1)
    M.DEST = OUT
    ev = {"tell_end": 8, "strike_on": 8, "strike_off": 8 + N, "recover_end": len(frames) - 1}
    socks = [M.sockets_from_silhouette(f) for f in frames]
    M.write_clip(strip, "roll", holds, ev, "rig bake of Run 46's roll ball (frame 8) with per-part lag (tools/r49r/make_ball.py); the curl-in is Run 46's own frames, the uncurl is the curl-in played backwards",
                 tempo={"first": [40, 52, 30], "learned": [26, 52, 30]}, sockets=socks)
    j = json.loads((OUT / "roll.json").read_text())
    j["hold"] = [8, 8 + N - 1]
    ys = np.where(np.concatenate([f[..., 3] for f in spin], axis=1) > 0)
    j["center_above_ground"] = 53
    (OUT / "roll.json").write_text(json.dumps(j, separators=(",", ":")))
    # tell twins: the same recolour as every Run 46 twin
    sys.path.insert(0, str(ROOT / "tools/r45b"))
    import shutil
    import subprocess
    import recolour_clip as RC
    for tag in ("red", "gold"):
        img = RC.recolour(strip, RC.RAMPS[tag])
        Image.fromarray(img).save(OUT / f"roll_{tag}.png")
        subprocess.run([sys.executable, str(ROOT / "tools/r46a/snap_palette.py"), str(OUT / f"roll_{tag}.png")], check=True, capture_output=True)
        shutil.copy(OUT / "roll.json", OUT / f"roll_{tag}.json")
    # the impact squash: the settled ball squashed about its ground contact
    land = []
    for sx, sy in ((1.14, 0.80), (1.07, 0.90), (1.0, 1.0)):
        pose = spin_pose(0)
        pose["__root"] = {"dx": 0, "dy": 0, "sx": sx, "sy": sy, "pivot": [133.6, 146.0]}
        land.append(ground(rig.render(pose)))
    lstrip = np.concatenate(land, axis=1)
    M.write_clip(lstrip, "roll_land", [2, 2, 2], {"tell_end": 0, "strike_on": 0, "strike_off": 2, "recover_end": 2}, "the ball's impact squash (tools/r49r/make_ball.py)", sockets=[M.sockets_from_silhouette(f) for f in land])
    for tag in ("red", "gold"):
        img = RC.recolour(lstrip, RC.RAMPS[tag])
        Image.fromarray(img).save(OUT / f"roll_land_{tag}.png")
        subprocess.run([sys.executable, str(ROOT / "tools/r46a/snap_palette.py"), str(OUT / f"roll_land_{tag}.png")], check=True, capture_output=True)
        shutil.copy(OUT / "roll_land.json", OUT / f"roll_land_{tag}.json")
    # a 3x contact sheet of the spin
    from PIL import ImageDraw
    k = 2
    cols = 7
    sel = spin[::2] + [spin[-1]]
    w, h = 150 * k, 130 * k
    sh = Image.new("RGB", (cols * w, ((len(sel) + cols - 1) // cols) * h), (60, 70, 100))
    d = ImageDraw.Draw(sh)
    for i, f in enumerate(sel):
        t = Image.fromarray(f).crop((55, 25, 205, 155)).resize((w, h), Image.NEAREST)
        sh.paste(t, ((i % cols) * w, (i // cols) * h), t)
        d.text(((i % cols) * w + 4, (i // cols) * h + 4), str(2 * i), fill=(255, 255, 0))
    sh.save(ROOT / "proofs/r49/r/roll_spin_sheet.png")
    print("roll", len(frames), "drawings; lowest pixel rows", sorted({int(np.where(f[..., 3] > 0)[0].max()) for f in spin}))


if __name__ == "__main__":
    main()
