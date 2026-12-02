"""Run 51 R: the flight at an ANGLE on the leap drawing's jointed rig (tools/r50r/rig_leap50): the flight clip's own paddle loop (tracks50.flight_spec
poses 3-10, every other one, on twos) baked whole-body rotated (RotSprite offline, 2-degree quantum) into bins from nose-up to head-down, so the moves that
fly without a flight table (chain_dive's climb and dive, back_leap, wall_launch's strike: RimefangR46.draw_flight with no k) stop showing Run 45's
angle-binned leap strips (Q's audit, item 1). One clip, assets/bosses/rimefang_r51/flight_ang{,_red}: drawing = bin * PADDLE + paddle; the cell's
(anchor_x, ground_y) is the body's MIDDLE (origin "middle": a flight flies its middle on the node's origin).

  python tools/r51r/flight_ang.py [--ship]   -> tools/r51r/wip_flight/ (or with --ship assets/bosses/rimefang_r51/) flight_ang{,_red}.{png,json}
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r49r"))
sys.path.insert(0, str(ROOT / "tools/r50r"))
sys.path.insert(0, str(HERE))
import clip50  # noqa: E402
import tracks50  # noqa: E402
import bridge51  # noqa: E402

OUT = ROOT / "assets/bosses/rimefang_r51" if "--ship" in sys.argv else HERE / "wip_flight"  # --ship writes the game's copy (R5)
BINS = list(range(-75, 76, 15))  # degrees, nose-down positive (image y down), facing right; 15-degree steps (11 bins x 5 = 55 cells: ONE sheet row at 288 px, R3)
LOOP = [3, 6, 9]  # the flight clip's paddle loop poses, every third (a 6-tick loop on twos)
CW = CH = 288
PIV = (118, 84)  # the leap rig's body middle (tracks50._fl's root pivot)
OFF = (CW // 2 - PIV[0], CH // 2 - PIV[1])


LAUNCH = 2  # per bin, before the paddle loop: (0) the standing crouch (the pounce's drawing 4, unrotated, its feet 44 px under the middle), (1) the compact
# leap (x_pounce_flight's drawing 1) turned half the bin's angle: a flight that starts from the floor or a wall gathers before it stretches (Run 51 R)


def _crouch_cell() -> tuple[np.ndarray, dict]:
    fr, d = bridge51.load("pounce")
    c = fr[4]
    out = np.zeros((CH, CW, 4), np.uint8)
    ax, gy = int(d["anchor_x"]), int(d["ground_y"])
    ox, oy = CW // 2 - ax, CH // 2 + 44 - gy  # RimefangR46.BODY_CY = 44: a standing drawing's feet 44 px under the body's middle
    out[oy:oy + c.shape[0], ox:ox + c.shape[1]] = c
    s = {k: [int(v[0]) + ox, int(v[1]) + oy] for k, v in d["sockets"][4].items()}
    return out, s


def build() -> tuple[list[np.ndarray], list[dict]]:
    rg = clip50.load_rigs()["leap50"]
    fl = tracks50.flight_spec()["second_poses"]
    compact = bridge51.pounce_flight()["poses"][1]
    crouch, crouch_s = _crouch_cell()
    frames, socks = [], []
    for b in BINS:
        frames.append(crouch)
        socks.append(crouch_s)
        pose = {k: dict(v) for k, v in compact.items()}
        root = pose.setdefault("__root", {})
        root["rot"] = float(b) * 0.5  # half the bin: the launch turns in even steps (the crouch 0, the compact half, the stretch the bin; R46Look holds the angle through the launch)
        root["pivot"] = list(PIV)
        root["dy"] = 0
        frames.append(rg.render(pose, canvas=(CW, CH), offset=OFF))
        s = {}
        for k, xy in rg.sock0.items():
            x, y = rg.point(rg.sock_part[k], tuple(xy), pose)
            s[k] = [int(round(x + OFF[0])), int(round(y + OFF[1]))]
        socks.append(s)
        for li in LOOP:
            pose = {k: dict(v) for k, v in fl[li].items()}
            root = pose.setdefault("__root", {})
            root["rot"] = float(b)
            root["pivot"] = list(PIV)
            root["dy"] = 0  # the body's middle stays on the pivot (the loop's 1-2 px bob comes back through the paddle)
            fr = rg.render(pose, canvas=(CW, CH), offset=OFF)
            frames.append(fr)
            s = {}
            for k, xy in rg.sock0.items():
                x, y = rg.point(rg.sock_part[k], tuple(xy), pose)
                s[k] = [int(round(x + OFF[0])), int(round(y + OFF[1]))]
            socks.append(s)
    return frames, socks


def main() -> None:
    frames, socks = build()
    n = len(frames)
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(bridge51.sheet(frames)).save(OUT / "flight_ang.png")
    meta = {"cell": [CW, CH], "frames": n, "holds": [1, 1] * 0 + [2] * n, "events": {"tell_end": 0, "strike_on": 0, "strike_off": n - 1, "recover_end": n - 1},
            "origin": "middle", "ground_y": CH // 2, "anchor_x": CW // 2, "sockets": socks, "kind": "loop", "loop": True,
            "bins": BINS, "paddle": len(LOOP), "launch": LAUNCH, "tempo": {"first": [2 * len(LOOP)], "learned": [2 * len(LOOP)]},
            "spec": "tools/r51r/flight_ang.py", "source": "rig bake of the approved leap drawing (tools/r51r/flight_ang.py, Run 51 R): the flight's paddle loop at angles"}
    (OUT / "flight_ang.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8", newline="\n")
    sys.path.insert(0, str(ROOT / "tools/r45b"))
    import recolour_clip as RC  # noqa: E402
    a = np.array(Image.open(OUT / "flight_ang.png").convert("RGBA"))
    Image.fromarray(RC.recolour(a, RC.RAMPS["red"])).save(OUT / "flight_ang_red.png")
    subprocess.run([sys.executable, str(ROOT / "tools/r46a/snap_palette.py"), str(OUT / "flight_ang_red.png")], check=True, capture_output=True)
    shutil.copy(OUT / "flight_ang.json", OUT / "flight_ang_red.json")
    print("flight_ang", n, "drawings,", len(BINS), "bins x", len(LOOP), "paddles ->", OUT)


if __name__ == "__main__":
    main()
