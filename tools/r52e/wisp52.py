"""Run 52 lane E: the Rime Wisp to Rimefang's standard: a NEW rig (tools/r45m/clipkit.py + bake52) cut from the ONE approved idle drawing: hood, throwing arm (with the ice crystal it holds), the two robe tails, body.
python tools/r52e/wisp52.py [--write]
  base sheet  (64 x 64, anchor 32,62): idle 8 x 4 ticks (the tails drift, the hood tips, the crystal hand bobs), walk = the same drift (a hovering ghost has no gait: the walk clip is the idle's drawings leaning into the move)
  extra sheet (96 x 80, anchor 48,78): needle_tell 8 drawings = 40 (it hunches in, the hood tips down, the arm winds back and up with the crystal, eyes + hood rim go crimson, a 12-tick freeze),
    needle_strike 3 x 2 = 6 (the arm snaps forward, the crystal leaves the hand), needle_recover 9 = 36 (12-tick end pose, the arm drifts back, a 3-drawing settle at 4 ticks), hurt 4, death 8
tell 40 / active 6 / recover 36, rect, knock unchanged (tests/r52_e_data_test.gd).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r45m"))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
sys.path.insert(0, str(Path(__file__).resolve().parent))
from trim import trim_sheet  # noqa: E402
import bake52  # noqa: E402

SHIP = ROOT / "assets/enemies/snow/wisp"
OUT = ROOT / "assets/enemies_r52/snow/wisp"
WORK = ROOT / "proofs/r52/e/work/wisp"
PROOF = ROOT / "proofs/r52/e/wisp"
CELL_B = (64, 64)
ANCHOR_B = (32, 62)
CELL = (96, 80)
OFF = (16, 16)
ANCHOR = (48, 78)
RED = (0xff, 0x3b, 0x2f)
CRIMSON = (0xe0, 0x31, 0x4a)
HOT = (0xff, 0x5a, 0x5a)


def sh(poly: list[list[float]]) -> list[list[float]]:
    return [[x + OFF[0], y + OFF[1]] for x, y in poly]


def pv(x: float, y: float) -> list[float]:
    return [x + OFF[0], y + OFF[1]]


def rig(src_rel: str, frames: list[dict]) -> dict:
    return {
        "source": src_rel,
        "keep_source_colours": True,
        "parts": [
            {"name": "head", "keep_top": 0, "poly": sh([[20, 0], [48, 0], [48, 28], [40, 29.5], [20, 29.5]]), "colours": "any", "pivot": pv(34, 27), "parent": "body", "z": 3},
            {"name": "arm", "poly": sh([[45.5, 18], [63, 18], [63, 48], [45.5, 48]]), "colours": "any", "pivot": pv(46, 33), "parent": "body", "z": 2},
            {"name": "tail", "poly": sh([[5, 38], [29, 38], [29, 64], [5, 64]]), "colours": "any", "pivot": pv(29, 42), "parent": "body", "z": 0},
            {"name": "body", "poly": None, "pivot": pv(34, 40), "parent": None, "z": 1},
        ],
        "frames": frames,
    }


def fr(body=(0, 0, 0), head=0, arm=(0, 0, 0), tail=0, glow=0.0, throw=0) -> dict:
    return {"body": {"rot": body[0], "dx": body[1], "dy": body[2]}, "head": {"rot": head}, "arm": {"rot": arm[0], "dx": arm[1], "dy": arm[2]}, "tail": {"rot": tail}, "_glow": glow, "_throw": throw}


IDLE_TAIL = [0, 3, 6, 8, 6, 3, 0, -3]
IDLE_DY = [0, -1, -1, -2, -2, -1, -1, 0]
IDLE_HEAD = [0, 1, 2, 2, 1, 0, -1, -1]
IDLE_ARM = [0, -2, -3, -3, -2, 0, 2, 2]
IDLE = [fr(body=(0, 0, IDLE_DY[i]), head=IDLE_HEAD[i], arm=(IDLE_ARM[i], 0, 0), tail=IDLE_TAIL[i]) for i in range(8)]
IDLE_H = [4] * 8
WALK = [fr(body=(3, 0, IDLE_DY[i]), head=IDLE_HEAD[i] + 2, arm=(IDLE_ARM[i] - 4, 0, 0), tail=IDLE_TAIL[i] - 10) for i in range(8)]  # leaning into the drift, tails trailing

TELL = [
    fr(body=(-1, 0, 1), head=3, arm=(-6, 0, 0), tail=4, glow=0.1),
    fr(body=(-3, -1, 2), head=6, arm=(-20, 0, 0), tail=8, glow=0.25),
    fr(body=(-5, -1, 2), head=9, arm=(-38, 0, -1), tail=12, glow=0.4),
    fr(body=(-7, -2, 2), head=11, arm=(-55, 0, -2), tail=16, glow=0.55),
    fr(body=(-9, -2, 2), head=12, arm=(-72, 0, -3), tail=20, glow=0.7),
    fr(body=(-10, -3, 3), head=13, arm=(-88, 0, -3), tail=24, glow=0.85),
    fr(body=(-11, -3, 3), head=14, arm=(-100, -1, -4), tail=26, glow=1.0),
    fr(body=(-12, -4, 3), head=14, arm=(-108, -1, -4), tail=28, glow=1.0),
]
TELL_H = [4, 4, 4, 4, 4, 4, 4, 12]
STRIKE = [
    fr(body=(-2, 1, 1), head=2, arm=(-40, 1, -2), tail=14, glow=1.0, throw=1),
    fr(body=(4, 3, 0), head=-3, arm=(20, 3, 0), tail=-4, glow=1.0, throw=2),
    fr(body=(5, 3, 0), head=-4, arm=(28, 3, 1), tail=-8, glow=0.7, throw=2),
]
STRIKE_H = [2, 2, 2]
RECOVER = [
    fr(body=(5, 3, 0), head=-3, arm=(26, 3, 1), tail=-8, glow=0.4),
    fr(body=(4, 2, 0), head=-2, arm=(22, 2, 1), tail=-5, glow=0.2),
    fr(body=(3, 2, 0), head=-1, arm=(16, 1, 0), tail=-2),
    fr(body=(2, 1, 0), head=0, arm=(10, 1, 0), tail=2),
    fr(body=(1, 0, 0), head=1, arm=(5, 0, 0), tail=5),
    fr(body=(0, 0, 0), head=1, arm=(2, 0, 0), tail=7),
    fr(body=(0, 0, -1), head=0, arm=(0, 0, 0), tail=4),
    fr(body=(0, 0, -2), head=-1, arm=(-2, 0, 0), tail=0),
    fr(body=(0, 0, -1), head=0, arm=(-1, 0, 0), tail=-3),
]
RECOVER_H = [12, 4, 4, 4, 4, 2, 2, 2, 2]  # 36 ticks
HURT = [
    fr(body=(-6, -3, 0), head=-10, arm=(18, 0, 0), tail=18),
    fr(body=(-8, -4, 0), head=-14, arm=(26, 0, 0), tail=24),
    fr(body=(-4, -2, 0), head=-6, arm=(12, 0, 0), tail=12),
    fr(body=(-1, 0, 0), head=-2, arm=(3, 0, 0), tail=4),
]
HURT_H = [4, 4, 4, 4]
HURT_B = [  # a blow from behind: it pitches forward, the arm flings back, the tail streams ahead
    fr(body=(5, 3, 0), head=8, arm=(-10, 0, 0), tail=-14),
    fr(body=(7, 4, 0), head=11, arm=(-14, 0, 0), tail=-20),
    fr(body=(3, 2, 0), head=4, arm=(-7, 0, 0), tail=-9),
    fr(body=(1, 0, 0), head=2, arm=(-2, 0, 0), tail=-3),
]
DEATH = [
    fr(body=(-8, -4, 0), head=-14, arm=(26, 0, 0), tail=24),
    fr(body=(-4, -3, 2), head=-8, arm=(36, 0, 2), tail=18),
    fr(body=(2, -2, 5), head=-2, arm=(52, 0, 5), tail=10),
    fr(body=(8, -1, 9), head=8, arm=(68, 0, 9), tail=2),
    fr(body=(13, 0, 13), head=16, arm=(80, 1, 13), tail=-6),
    fr(body=(17, 1, 17), head=22, arm=(88, 1, 17), tail=-12),
    fr(body=(19, 1, 20), head=26, arm=(92, 1, 20), tail=-16),
    fr(body=(20, 1, 21), head=28, arm=(94, 1, 21), tail=-18),
]
DEATH_H = [4] * 8


def main() -> None:
    write = "--write" in sys.argv
    src = ck.source_png(SHIP / "wisp.png", (64, 64), 0, 0, CELL, OFF, WORK / "src_idle.png")
    ck.use_source_colours(src)
    rel = str(src.relative_to(ROOT)).replace("\\", "/")
    groups = [("idle", IDLE), ("walk", WALK), ("needle_tell", TELL), ("needle_strike", STRIKE), ("needle_recover", RECOVER), ("hurt", HURT), ("hurt_back", HURT_B), ("death", DEATH)]
    frames: list[dict] = []
    names: list[str] = []
    for nm, fl in groups:
        frames += fl
        names += [nm] * len(fl)
    baked = [Image.open(q).convert("RGBA") for q in bake52.bake(rig(rel, frames), WORK / "bake")]
    out: dict[str, list[Image.Image]] = {n: [] for n, _ in groups}
    for i, (nm, im) in enumerate(zip(names, baked)):
        f = ck.Frame(im)
        g = float(frames[i]["_glow"])
        if g > 0:  # the eyes (cyan) and a rim of the hood go crimson as the throw builds
            def eyes(r: int, gg: int, b: int, g=g):
                if r < 150 and gg > 230 and b > 235:  # the eyes only (135, 241, 245), never the pale hood and body
                    return RED if g >= 0.4 else CRIMSON
                return None
            f.recolour((0, 0, CELL[0], CELL[1]), eyes) if g >= 0.1 else None
        out[nm].append(f.done())
        (WORK / "final").mkdir(parents=True, exist_ok=True)
        out[nm][-1].save(WORK / "final" / f"{nm}_{len(out[nm]) - 1:02d}.png")
    hold_of = {"idle": IDLE_H, "walk": IDLE_H, "needle_tell": TELL_H, "needle_strike": STRIKE_H, "needle_recover": RECOVER_H, "hurt": HURT_H, "hurt_back": HURT_H, "death": DEATH_H}
    ck.contact_sheet(out, PROOF / "wisp_r52_3x.png", PROOF / "wisp_r52_sil_3x.png", scale=2, holds=hold_of)
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[(i + 1) % len(frs)]) for i in range(len(frs) - (0 if nm in ("idle", "walk") else 1))), 1), "ticks", sum(hold_of[nm]))
    if write:
        OUT.mkdir(parents=True, exist_ok=True)
        ship_j = json.loads((SHIP / "wisp.json").read_text(encoding="utf-8"))
        sheet = Image.open(SHIP / "wisp.png").convert("RGBA")
        keep = {nm: [sheet.crop((i * 64, int(cd["row"]) * 64, (i + 1) * 64, (int(cd["row"]) + 1) * 64)) for i in range(int(cd["frames"]))] for nm, cd in ship_j["clips"].items()}
        base_all: dict[str, list[Image.Image]] = {}
        meta: dict[str, dict] = {}
        for nm in ("tell", "attack"):  # the shipped tell / attack (a row combination with R45 OFF); idle, walk, hurt, death are the extra sheet's
            base_all[nm] = keep[nm]
            meta[nm] = {"fps": int(ship_j["clips"][nm]["fps"]), "loop": bool(ship_j["clips"][nm]["loop"])}
        entry = ck.write_extra_sheet(OUT / "wisp.png", base_all, CELL_B, ANCHOR_B, meta)
        base_json = {"cell": list(CELL_B), "anchor": list(ANCHOR_B), "clips": entry["clips"], "r52_bar": "full", "air": True,
                     "_about": "Run 52 lane E: tools/r52e/wisp52.py: a hovering ghost (air: no feet row); idle / walk / the throw clips / hurt / death are in the extra sheet (rig-baked on the ONE approved drawing; idle and walk at 4 ticks a drawing: a bob can rise above the 64 px base cell)."}
        for nm2, cd2 in base_json["clips"].items():
            cd2.pop("holds", None)
        xclips, xcell, xanchor = trim_sheet({k: out[k] for k in ("idle", "walk", "needle_tell", "needle_strike", "needle_recover", "hurt", "hurt_back", "death")}, ANCHOR)
        extra = ck.write_extra_sheet(OUT / "wisp_r52.png", xclips, xcell, xanchor,
                                     {"idle": {"holds": IDLE_H, "fps": 15, "loop": True, "raw": True},
                                      "walk": {"holds": IDLE_H, "fps": 15, "loop": True, "raw": True},
                                      "needle_tell": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True},
                                      "needle_strike": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
                                      "needle_recover": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True, "loop_from": 6},
                                      "hurt": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "hurt_back": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "death": {"holds": DEATH_H, "fps": 15, "loop": False}})
        base_json["extra"] = [extra]
        (OUT / "wisp.json").write_text(json.dumps(base_json, indent=1) + "\n", encoding="utf-8", newline="\n")
        for old in ("wisp_r45.png", "wisp_r45.png.import"):
            q = OUT / old
            if q.exists():
                q.unlink()
        print("wrote", OUT)


if __name__ == "__main__":
    main()
