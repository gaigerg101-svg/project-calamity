"""Run 55 lane A: the Flare Kite on method (ii) (pinned 23:46): a rig on its ONE approved drawing (assets/enemies/wl_kite drawing 0): the canvas sail, the
cross-bar (the body), the lantern on its hook (it swings), the ribbon tail in two pieces (it trails); hurt and death ONE drawn pose each (from style,
batches 51 / 52) moved rigidly. The flare (data/enemies/wl_kite.json: tell 36 / active 8 / recover 40, unchanged) as its own tell / strike / RECOVERY:
  flare_tell_r55    6 drawings = 36: the sail tips back (the other way first), then flares forward and down while the lantern swings far back, a freeze
  flare_attack_r55  3 = 8: the lantern swings through (a smear) and drops the flare at the bottom of its arc
  flare_recover_r55 7 = 40: the lantern's swing dies away (it overshoots, swings back, settles) under a sail that rocks against it
python tools/r55a/kite55.py [--write]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for d in ("tools/r45m", "tools/r52e"):
    sys.path.insert(0, str(ROOT / d))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
import bake55  # noqa: E402
import trooper55 as t  # noqa: E402

SHIP = ROOT / "assets/enemies/wl_kite"
SRC = HERE / "src" / "kite_idle.png"
PROOF = ROOT / "proofs/r55/a/kite"
CELL = (64, 66)
ANCHOR = (34, 25)
HURT_SRC = HERE / "src" / "kite_hurt_b51c01.png"
DEATH_SRC = HERE / "src" / "kite_death_b52c12.png"
SMEAR = [(0xf4, 0xee, 0xe0), (0xb8, 0xa5, 0x8a)]  # the lantern's arc: pale, never crimson or gold

PARTS = [
    {"name": "sail", "poly": [[20, 6], [41, 6], [41, 34.5], [20, 34.5]], "colours": "any", "pivot": [32, 36], "parent": "body", "z": 2},
    {"name": "lantern", "poly": [[37, 38.5], [49, 38.5], [49, 53], [37, 53]], "colours": "any", "pivot": [42, 37], "parent": "body", "z": 3},
    {"name": "tail1", "poly": [[21.5, 38.5], [34, 38.5], [34, 53], [21.5, 53]], "colours": "any", "pivot": [32, 38], "parent": "body", "z": 1},
    {"name": "tail2", "poly": [[7, 40], [21.5, 40], [21.5, 53], [7, 53]], "colours": "any", "pivot": [21, 48], "parent": "tail1", "z": 1},
    {"name": "body", "poly": None, "pivot": [32, 36], "parent": None, "z": 2},
]


def ensure_src() -> None:
    if not SRC.exists():
        Image.open(SHIP / "wl_kite.png").convert("RGBA").crop((0, 0, CELL[0], CELL[1])).save(SRC)


def pose(body=0.0, bdx=0.0, bdy=0.0, sail=0.0, lan=0.0, t1=0.0, t2=0.0, smear=0) -> dict:
    """body = the whole kite's tilt about its cross-bar; sail = the canvas against the bar; lan = the lantern's swing about its hook (+ back, - forward);
    t1 / t2 = the ribbon tail's two pieces."""
    def r(a, dx=0.0, dy=0.0):
        return {"rot": a, "dx": dx, "dy": dy}
    return {"body": r(body, bdx, bdy), "sail": r(sail), "lantern": r(lan), "tail1": r(t1), "tail2": r(t2), "_smear": smear}


GUARD = pose()
TELL = [
    pose(body=-3, sail=-6, lan=8, t1=-3, t2=-4),                    # 0 the other way first: it tips back, the lantern lags
    pose(body=2, sail=6, lan=18, t1=-6, t2=-8),                     # 1 the sail flares forward
    pose(body=5, bdy=1, sail=12, lan=28, t1=-8, t2=-12),             # 2 the lantern swings far back
    pose(body=7, bdy=1, sail=16, lan=36, t1=-10, t2=-15),            # 3
    pose(body=8, bdy=2, sail=18, lan=40, t1=-11, t2=-16),            # 4 the freeze, at the top of its back-swing
    pose(body=8, bdy=2, sail=19, lan=42, t1=-12, t2=-18),            # 5 a 1 px creep (the wick's last flare)
]
TELL_H = [3, 5, 5, 5, 11, 7]  # 36
for _f in TELL[2:]:
    _f["_wick"] = 1
STRIKE = [
    pose(body=4, bdy=1, sail=10, lan=0, t1=-6, t2=-8, smear=1),      # 0 it swings through
    pose(body=-2, sail=-2, lan=-38, t1=2, t2=4, smear=2),            # 1 forward: the flare drops at the bottom of the arc
    pose(body=-3, sail=-4, lan=-44, t1=4, t2=8),                     # 2 the top of the forward swing
]
STRIKE_H = [3, 3, 2]  # 8
STRIKE[0]["_wick"] = 1
STRIKE[1]["_wick"] = 1
RECOVER = [
    pose(body=-3, sail=-5, lan=-30, t1=6, t2=10),                    # it swings back
    pose(body=1, sail=2, lan=16, t1=2, t2=4),
    pose(body=2, sail=4, lan=22, t1=-2, t2=-3),                      # overshoot
    pose(body=-1, sail=-2, lan=-10, t1=-3, t2=-5),
    pose(body=-1, sail=-1, lan=-14, t1=1, t2=2),
    pose(body=0, sail=1, lan=6, t1=1, t2=1),
    GUARD,
]
RECOVER_H = [6, 6, 6, 6, 6, 5, 5]  # 40


def rig(frames: list[dict]) -> dict:
    return {"source": str(SRC.relative_to(ROOT)).replace("\\", "/"), "keep_source_colours": True, "parts": PARTS, "frames": frames}


def smear(im: Image.Image, level: int) -> Image.Image:
    """A solid pale arc behind the lantern's swing (2 rows), never dotted, never crimson or gold."""
    if not level:
        return im
    f = ck.Frame(im)
    a = np.array(im)[..., 3] > 0
    sub = a[40:, :]
    ys, xs = np.where(sub)
    if len(xs) == 0:
        return im
    lx, ly = int(xs.max()), int(ys.max()) + 40
    n = 6 if level == 1 else 9
    for k in range(n):
        x, y = lx - 4 - k, ly - 2 - (k * k) // 12
        f.put(x, y, SMEAR[0] if k < n // 2 else SMEAR[1], under=True)
        if k < n - 3:
            f.put(x, y - 1, SMEAR[1], under=True)
    return f.done()


CRIMSON = (0xe0, 0x31, 0x4a)  # the shipped tell's wick (assets/enemies/wl_kite tell 2-5, strike 0-2): danger, the brightest thing


def wick(im: Image.Image, own: np.ndarray) -> Image.Image:
    """The lantern's flame turns crimson (the shipped tell does from its 3rd drawing): the lantern part's warm bright pixels, nothing else."""
    a = np.array(im)
    li = [p["name"] for p in PARTS].index("lantern")
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    m = (own == li) & (a[..., 3] > 0) & (r > 170) & (g > 70) & (b < 120) & (r > g + 30)
    a[m, 0], a[m, 1], a[m, 2] = CRIMSON
    return Image.fromarray(a)


def bake_clip(frames: list[dict], tag: str):
    res = bake55.bake(rig(frames), PROOF / "work" / tag)
    ims = []
    for (im, own, _), p in zip(res, frames):
        if p.get("_wick"):
            im = wick(im, own)
        ims.append(smear(im, int(p.get("_smear", 0))))
    return ims, [o for _, o, _ in res], [k for _, _, k in res]


def place(png: Path, dx: int = 0, dy: int = 0) -> Image.Image:
    """A drawn pose centred where the kite's own drawing sits in its cell (a flier: no ground line)."""
    a = np.array(Image.open(png).convert("RGBA"))
    ref = np.array(Image.open(SRC).convert("RGBA"))
    a = t.own_colours(a, ref)
    ys, xs = np.where(a[..., 3] > 0)
    piece = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    rys, rxs = np.where(ref[..., 3] > 0)
    cx, cy = (rxs.min() + rxs.max()) / 2.0, (rys.min() + rys.max()) / 2.0
    out = np.zeros((CELL[1], CELL[0], 4), dtype=np.uint8)
    x0 = int(round(cx - piece.shape[1] / 2)) + dx
    y0 = int(round(cy - piece.shape[0] / 2)) + dy
    sx0, sy0 = max(0, -x0), max(0, -y0)
    x0c, y0c = max(0, x0), max(0, y0)
    h = min(piece.shape[0] - sy0, CELL[1] - y0c)
    w = min(piece.shape[1] - sx0, CELL[0] - x0c)
    out[y0c:y0c + h, x0c:x0c + w] = piece[sy0:sy0 + h, sx0:sx0 + w]
    return Image.fromarray(out)


def clips() -> tuple[dict, dict]:
    ensure_src()
    ck.use_source_colours(SRC)
    out = {"flare_tell_r55": bake_clip(TELL, "t")[0], "flare_attack_r55": bake_clip(STRIKE, "a")[0], "flare_recover_r55": bake_clip(RECOVER, "r")[0]}
    reel = bake_clip([pose(body=-10, sail=-8, lan=20, t1=6, t2=8), pose(body=-5, sail=-3, lan=-10, t1=3, t2=4)], "reel")[0]
    meta = {
        "flare_tell_r55": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 4},
        "flare_attack_r55": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
        "flare_recover_r55": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True},
    }
    if HURT_SRC.exists():
        out["hurt_r55"] = [place(HURT_SRC, -1), place(HURT_SRC, -2), place(HURT_SRC, -2, 1)] + reel
        meta["hurt_r55"] = {"holds": [3, 5, 6, 6, 6], "fps": 12, "loop": False, "raw": True, "loop_from": 3}
    if DEATH_SRC.exists():
        out["death_r55"] = [place(HURT_SRC if HURT_SRC.exists() else DEATH_SRC, -2), place(DEATH_SRC), place(DEATH_SRC, 0, 2), place(DEATH_SRC, 0, 5)]
        meta["death_r55"] = {"holds": [4, 6, 6, 8], "fps": 10, "loop": False, "raw": True}
    for k, v in meta.items():
        assert len(v["holds"]) == len(out[k]), k
    assert sum(TELL_H) == 36 and sum(STRIKE_H) == 8 and sum(RECOVER_H) == 40
    return out, meta


def write_sheet() -> None:
    from trim import trim_sheet
    out, meta = clips()
    ck.contact_sheet(out, PROOF / "kite_r55_3x.png", PROOF / "kite_r55_sil_3x.png", scale=3, holds={k: v["holds"] for k, v in meta.items()})
    xclips, xcell, xanchor = trim_sheet(out, ANCHOR, include_anchor=False)
    entry = ck.write_extra_sheet(SHIP / "wl_kite_r55.png", xclips, xcell, xanchor, meta)
    entry["_about"] = ("Run 55 lane A: tools/r55a/kite55.py (method ii: the rig on its drawing: sail, bar, lantern on its hook, the ribbon in two; hurt / death ONE drawn "
                       "pose each, batches 51 / 52); loaded by EnemyArt only while R55Scope.enemy_anim(). The flare now has a recovery: the lantern's swing dies away")
    (SHIP / "wl_kite_r55.json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)
    print("wrote", SHIP / "wl_kite_r55.png", xcell, xanchor, {k: len(v) for k, v in out.items()})


if __name__ == "__main__":
    if "--write" in sys.argv:
        write_sheet()
    else:
        o, m = clips()
        ck.contact_sheet(o, PROOF / "kite_r55_3x.png", None, scale=3, holds={k: v["holds"] for k, v in m.items()})
