"""Run 55 lane A, bake-off subject 1 (the known-good control): the Votive Ram's charge on Run 52's rig (tools/r52e/ram52.py parts, tools/r54e/ram54.py
gallop), baked through bake55 so the still-part check has owner maps. The ram's charge as shipped (R52 tell + R54 gallop + R52 recover) IS method (i).
python tools/r55a/ram55.py   (writes proofs/r55/a/ram/ frames for the bake-off; no sheet)"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for d in ("tools/r45m", "tools/r52e", "tools/r54e"):
    sys.path.insert(0, str(ROOT / d))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
import bake55  # noqa: E402
import ram52  # noqa: E402
import ram54  # noqa: E402

PROOF = ROOT / "proofs/r55/a/ram"
SRC = HERE / "src" / "ram_idle_pad.png"


def source() -> tuple[str, int]:
    if not SRC.exists():
        ck.source_png(ram52.SHIP / "ram.png", (96, 64), 0, 0, ram52.CELL, ram52.OFF, SRC)
    ck.use_source_colours(SRC)
    ground = int(np.where(np.array(Image.open(SRC).convert("RGBA"))[..., 3] > 0)[0].max())
    return str(SRC.relative_to(ROOT)).replace("\\", "/"), ground


CLIPS = {"charge_tell": (ram52.TELL, ram52.TELL_H), "charge_strike": (ram54.STRIKE54, ram54.STRIKE54_H), "charge_recover": (ram52.RECOVER, ram52.RECOVER_H)}


def bake_all(parts_override=None, tag="i"):
    rel, ground = source()
    out = {}
    for nm, (frames, holds) in CLIPS.items():
        r = ram52.rig(rel, ground, frames)
        if parts_override is not None:
            r["parts"] = parts_override(r["parts"])
        res = bake55.bake(r, PROOF / "work" / tag / nm)
        out[nm] = ([ck.Frame(im).done() for im, _, _ in res], [o for _, o, _ in res], [k for _, _, k in res], holds, [p["name"] for p in r["parts"]])
    return out


if __name__ == "__main__":
    o = bake_all()
    for nm, v in o.items():
        print(nm, len(v[0]))
    Image.open(SRC).save(PROOF / "src.png") if PROOF.exists() else None


# ---- method (ii): the drawn legs of batch 10 (inpaint beside the ram, ONE image), mapped onto the ram's own colours, replacing the near fore / hind legs
LEGS_SRC = HERE / "src" / "ram_legs_b10.png"  ## batch 10, candidate 0
NEW_LEGS = {"fore_n2": ((75, 45, 90, 77), "fore_n"), "hind_n2": ((100, 46, 121, 87), "hind_n")}


def leg_layers() -> dict[str, str]:
    import trooper55
    src = np.array(Image.open(LEGS_SRC).convert("RGBA"))
    ref = np.array(Image.open(SRC).convert("RGBA"))
    rel, ground = source()
    rest = bake55.bake(ram52.rig(rel, ground, [{}]), None)[0][1]
    names = [p["name"] for p in ram52.rig(rel, ground, [{}])["parts"]]
    out = {}
    for nm, ((x0, y0, x1, y1), old) in NEW_LEGS.items():
        piece = trooper55.own_colours(src[y0:y1 + 1, x0:x1 + 1], ref)
        ys, xs = np.where(rest == names.index(old))
        bx = int(xs[ys >= ys.max() - 3].mean())  # the old hoof's centre
        dx = bx - (x0 + x1) // 2
        dy = ground - y1
        lay = np.zeros_like(ref)
        lay[y0 + dy:y1 + 1 + dy, x0 + dx:x1 + 1 + dx] = piece
        p = HERE / "parts" / f"ram_{nm}.png"
        p.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(lay).save(p)
        out[nm] = str(p.relative_to(ROOT)).replace("\\", "/")
    return out


def parts_ii(parts: list[dict]) -> list[dict]:
    lp = leg_layers()
    base = []
    for p in parts:
        q = dict(p)
        if q["name"] in ("fore_n", "hind_n"):
            q["drop"] = [q["name"]]
        base.append(q)
    piv = {p["name"]: p["pivot"] for p in parts}
    return base + [{"name": nm, "layer": lp[nm], "poly": None, "pivot": piv[old], "parent": None, "z": 0} for nm, (_, old) in NEW_LEGS.items()]


def frames_ii(frames: list[dict]) -> list[dict]:
    out = []
    for f in frames:
        g = dict(f)
        g["fore_n2"] = f.get("fore_n", {})
        g["hind_n2"] = f.get("hind_n", {})
        out.append(g)
    return out


def bake_ii():
    rel, ground = source()
    out = {}
    for nm, (frames, holds) in CLIPS.items():
        r = ram52.rig(rel, ground, frames_ii(frames))
        r["parts"] = parts_ii(r["parts"])
        res = bake55.bake(r, PROOF / "work" / "ii" / nm)
        out[nm] = ([ck.Frame(im).done() for im, _, _ in res], [o for _, o, _ in res], [k for _, _, k in res], holds, [p["name"] for p in r["parts"]])
    return out
