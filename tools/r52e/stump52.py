"""Run 52 lane E: the Rime Stump (Snow) and the Mawroot (Forest, same drawing recoloured) to Rimefang's standard: ONE rig cut from the approved idle_r45 drawing (row 3, drawing 0 of the R45 extra sheet):
the head (spiked crown + the maw), the front roots, the rear roots, the trunk (body).
python tools/r52e/stump52.py <snow/stump|forest/mawroot> [--write]     (run tools/r52e/cheap_pass.py for the id first: the base clips come from it)
  extra sheet (trimmed): bite_tell 7 drawings = 36 (it rears back and the crown tips up, the front roots dig in, a 12-tick freeze), bite_strike 3 = 10 (the head snaps down and forward), bite_recover 10 = 74
  (a 12-tick low end pose, the head rises over six drawings at 4 ticks, a 4-drawing breathing loop), idle_r45 8 x 4 ticks (breath, the crown stirs, the roots flex), hurt_r45 4, death_r45 8
tell 36 / active 10 / recover 74, rect, knock unchanged (tests/r52_e_data_test.gd).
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
import bake52  # noqa: E402
from trim import trim_sheet  # noqa: E402

TARGETS = {
    "snow/stump": {"src": ROOT / "assets/enemies/snow/stump/stump_r45.png", "out": ROOT / "assets/enemies_r52/snow/stump", "name": "stump", "extra": "stump_r52.png", "old_extra": "stump_r45.png"},
    "forest/mawroot": {"src": ROOT / "assets/enemies/forest/mawroot/mawroot_r45.png", "out": ROOT / "assets/enemies_r52/forest/mawroot", "name": "mawroot", "extra": "mawroot_r52.png", "old_extra": "mawroot_r45.png"},
}
CELL = (120, 112)
ANCHOR = (48, 110)
SRC_ROW = 3  # idle_r45 in the shipped extra sheet


def rig(src_rel: str, frames: list[dict]) -> dict:
    return {
        "source": src_rel,
        "keep_source_colours": True,
        "parts": [
            {"name": "head", "keep_cols": 12, "poly": [[52, 34], [84, 34], [84, 84], [52, 84]], "colours": "any", "pivot": [58, 76], "parent": "body", "z": 3},
            {"name": "root_r", "keep_top": 6, "poly": [[56, 84.5], [86, 84.5], [86, 110], [56, 110]], "colours": "any", "pivot": [60, 86], "parent": None, "z": 0},
            {"name": "root_l", "keep_top": 6, "poly": [[6, 84.5], [34, 84.5], [34, 110], [6, 110]], "colours": "any", "pivot": [34, 86], "parent": None, "z": 0},
            {"name": "body", "poly": None, "pivot": [46, 100], "parent": None, "z": 1},
        ],
        "frames": frames,
    }


def fr(body=(0, 0, 0), head=0, rr=(0, 0, 0), rl=(0, 0, 0)) -> dict:
    def t(v):
        return {"rot": v[0], "dx": v[1], "dy": v[2]}
    return {"body": t(body), "head": {"rot": head}, "root_r": t(rr), "root_l": t(rl)}


IDLE = [fr(body=(0, 0, [0, 0, 1, 1, 1, 0, 0, 0][i]), head=[0, 1, 2, 3, 2, 1, 0, -1][i], rr=([0, 1, 2, 2, 1, 0, -1, -1][i], 0, 0), rl=([0, -1, -2, -2, -1, 0, 1, 1][i], 0, 0)) for i in range(8)]
IDLE_H = [4] * 8
TELL = [
    fr(body=(-1, 0, 0), head=-3, rr=(3, 0, 0), rl=(-2, 0, 0)),
    fr(body=(-2, 0, 0), head=-7, rr=(6, 0, 0), rl=(-4, 0, 0)),
    fr(body=(-3, -1, 0), head=-11, rr=(8, 0, 0), rl=(-6, 0, 0)),
    fr(body=(-4, -1, 0), head=-14, rr=(10, 0, 0), rl=(-7, 0, 0)),
    fr(body=(-5, -1, 0), head=-17, rr=(12, 0, 0), rl=(-8, 0, 0)),
    fr(body=(-5, -2, 0), head=-19, rr=(13, 0, 0), rl=(-9, 0, 0)),
    fr(body=(-6, -2, 0), head=-21, rr=(14, 0, 0), rl=(-10, 0, 0)),
]
TELL_H = [4, 4, 4, 4, 4, 4, 12]
STRIKE = [
    fr(body=(2, 2, 0), head=4, rr=(4, 0, 0), rl=(-3, 0, 0)),
    fr(body=(5, 4, 0), head=13, rr=(-4, 0, 0), rl=(-5, 0, 0)),
    fr(body=(6, 5, 0), head=16, rr=(-6, 0, 0), rl=(-6, 0, 0)),
]
STRIKE_H = [3, 4, 3]
RECOVER = [
    fr(body=(6, 5, 1), head=15, rr=(-6, 0, 0), rl=(-6, 0, 0)),
    fr(body=(5, 4, 1), head=12, rr=(-4, 0, 0), rl=(-5, 0, 0)),
    fr(body=(4, 3, 1), head=9, rr=(-2, 0, 0), rl=(-4, 0, 0)),
    fr(body=(3, 2, 0), head=10, rr=(0, 0, 0), rl=(-3, 0, 0)),
    fr(body=(2, 1, 0), head=6, rr=(1, 0, 0), rl=(-2, 0, 0)),
    fr(body=(1, 0, 0), head=3, rr=(2, 0, 0), rl=(-1, 0, 0)),
    fr(body=(0, 0, 0), head=0, rr=(1, 0, 0), rl=(0, 0, 0)),
    fr(body=(0, 0, 1), head=2, rr=(0, 0, 0), rl=(1, 0, 0)),
    fr(body=(0, 0, 1), head=3, rr=(-1, 0, 0), rl=(1, 0, 0)),
    fr(body=(0, 0, 0), head=1, rr=(0, 0, 0), rl=(0, 0, 0)),
]
RECOVER_H = [12, 4, 4, 4, 4, 4, 4, 4, 4, 4]  # 48 ticks, then the last 4 drawings loop to the 74
HURT = [
    fr(body=(-4, -3, 0), head=-14, rr=(6, 0, 0), rl=(-4, 0, 0)),
    fr(body=(-6, -4, 0), head=-18, rr=(8, 0, 0), rl=(-5, 0, 0)),
    fr(body=(-3, -2, 0), head=-8, rr=(4, 0, 0), rl=(-2, 0, 0)),
    fr(body=(-1, 0, 0), head=-2, rr=(1, 0, 0), rl=(0, 0, 0)),
]
HURT_H = [4, 4, 4, 4]
HURT_B = [  # a blow from behind: the trunk is shoved forward and the head snaps down and out
    fr(body=(4, 3, 0), head=12, rr=(-5, 0, 0), rl=(4, 0, 0)),
    fr(body=(6, 4, 0), head=16, rr=(-7, 0, 0), rl=(5, 0, 0)),
    fr(body=(3, 2, 0), head=7, rr=(-3, 0, 0), rl=(2, 0, 0)),
    fr(body=(1, 0, 0), head=2, rr=(-1, 0, 0), rl=(0, 0, 0)),
]
DEATH = [
    fr(body=(-6, -4, 0), head=-18, rr=(8, 0, 0), rl=(-5, 0, 0)),
    fr(body=(-2, -3, 3), head=-6, rr=(10, 0, 0), rl=(-8, 0, 0)),
    fr(body=(3, -2, 7), head=8, rr=(14, 0, 0), rl=(-12, 0, 0)),
    fr(body=(7, -1, 11), head=18, rr=(18, 0, 0), rl=(-16, 0, 0)),
    fr(body=(10, 0, 15), head=26, rr=(22, 0, 0), rl=(-20, 0, 0)),
    fr(body=(12, 0, 18), head=32, rr=(24, 0, 0), rl=(-22, 0, 0)),
    fr(body=(12, 0, 19), head=34, rr=(25, 0, 0), rl=(-23, 0, 0)),
    fr(body=(12, 0, 19), head=34, rr=(25, 0, 0), rl=(-24, 0, 0)),
]
DEATH_H = [4] * 8


def main() -> None:
    key = sys.argv[1]
    t = TARGETS[key]
    write = "--write" in sys.argv
    work = ROOT / "proofs/r52/e/work" / t["name"]
    proof = ROOT / "proofs/r52/e" / t["name"]
    src_sheet = Image.open(t["src"]).convert("RGBA")
    cell0 = src_sheet.crop((0, SRC_ROW * CELL[1], CELL[0], (SRC_ROW + 1) * CELL[1]))
    src_png = work / "src_idle.png"
    src_png.parent.mkdir(parents=True, exist_ok=True)
    cell0.save(src_png)
    ck.use_source_colours(src_png)
    rel = str(src_png.relative_to(ROOT)).replace("\\", "/")
    groups = [("idle_r45", IDLE), ("bite_tell", TELL), ("bite_strike", STRIKE), ("bite_recover", RECOVER), ("hurt_r45", HURT), ("hurt_back", HURT_B), ("death_r45", DEATH)]
    frames: list[dict] = []
    names: list[str] = []
    for nm, fl in groups:
        frames += fl
        names += [nm] * len(fl)
    baked = [Image.open(q).convert("RGBA") for q in bake52.bake(rig(rel, frames), work / "bake")]
    out: dict[str, list[Image.Image]] = {n: [] for n, _ in groups}
    for nm, im in zip(names, baked):
        out[nm].append(ck.Frame(im).done())
    hold_of = {"idle_r45": IDLE_H, "bite_tell": TELL_H, "bite_strike": STRIKE_H, "bite_recover": RECOVER_H, "hurt_r45": HURT_H, "hurt_back": HURT_H, "death_r45": DEATH_H}
    ck.contact_sheet(out, proof / f"{t['name']}_r52_3x.png", proof / f"{t['name']}_r52_sil_3x.png", scale=2, holds=hold_of)
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[(i + 1) % len(frs)]) for i in range(len(frs) - (0 if nm == "idle_r45" else 1))), 1), "ticks", sum(hold_of[nm]))
    if write:
        dst = t["out"]
        j = json.loads((dst / f"{t['name']}.json").read_text(encoding="utf-8"))
        assert j.get("r52_bar") in ("cheap", "full"), "run tools/r52e/cheap_pass.py for this id first"
        xclips, xcell, xanchor = trim_sheet(out, ANCHOR)
        entry = ck.write_extra_sheet(dst / t["extra"], xclips, xcell, xanchor,
                                     {"bite_tell": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True},
                                      "bite_strike": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
                                      "bite_recover": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True, "loop_from": 6},
                                      "idle_r45": {"holds": IDLE_H, "fps": 15, "loop": True, "raw": True, "loop_from": 0},
                                      "hurt_r45": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "hurt_back": {"holds": HURT_H, "fps": 15, "loop": False},
                                      "death_r45": {"holds": DEATH_H, "fps": 15, "loop": False}})
        j["extra"] = [entry]
        j["r52_bar"] = "full"
        j["_about"] = "Run 52 lane E: tools/r52e/stump52.py: the base clips are the cheaper pass's (the shipped drawings, idle retimed); the redone clips (idle_r45, bite_*, hurt_r45, death_r45) are rig-baked on the ONE approved drawing."
        (dst / f"{t['name']}.json").write_text(json.dumps(j, indent=1) + "\n", encoding="utf-8", newline="\n")
        for old in (t["old_extra"], t["old_extra"] + ".import"):
            q = dst / old
            if q.exists():
                q.unlink()
        print("wrote", dst)


if __name__ == "__main__":
    main()
