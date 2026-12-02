"""Run 55 lane A: the Wasteland Grenadier on method (ii) (pinned 23:46): a rig on its ONE approved drawing (the R43 idle drawing 0: head, body, the throwing
arm with its flask and fuse as their own parts so the flask leaves the hand on the release, two legs); hurt and death ONE drawn pose each (from style,
batches 41 c15, 42 c12 / c24) moved rigidly. Its in-context part sheet (batch 40) came out at 2-4x its size: rejected, its own parts are used.
The two attacks must not look alike (the brief): data/enemies/wl_grenadier.json, unchanged:
  spit      32 / 10 / 26: an UNDERARM toss: the arm swings down and back behind the hip, the body sits back, a freeze, the arm swings up and forward
            (release), a follow-through, then back
  heat_lob  32 / 10 / 40: an OVERARM heave: it crouches, the arm rises over the helmet and cocks far behind it, the body leans back, a freeze, the whip
            over the top (release), it folds forward on the follow-through and holds there (the punish window), then rises
python tools/r55a/grenadier55.py [--write]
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

SHIP = ROOT / "assets/enemies/wl_grenadier_r43"
SRC = HERE / "src" / "grenadier_idle.png"
PROOF = ROOT / "proofs/r55/a/grenadier"
CELL = (62, 50)
ANCHOR = (31, 47)
HURT_SRC = HERE / "src" / "grenadier_hurt_b41c15.png"
KNEEL_SRC = HERE / "src" / "grenadier_kneel_b42c12.png"
DOWN_SRC = HERE / "src" / "grenadier_down_b42c24.png"
SMEAR = [(0xd9, 0xcb, 0xb0), (0xb8, 0x95, 0x7e)]  # pale khaki: never gold, never crimson

PARTS = [
    {"name": "leg_b", "poly": [[21, 37.5], [29.5, 37.5], [29.5, 45], [21, 45]], "colours": "any", "pivot": [26, 38], "parent": None, "z": 0},
    {"name": "leg_f", "poly": [[29.5, 37.5], [39, 37.5], [39, 45], [29.5, 45]], "colours": "any", "pivot": [34, 38], "parent": None, "z": 0},
    {"name": "head", "poly": [[25, 8], [40, 8], [40, 20.5], [25, 20.5]], "colours": "any", "pivot": [31, 20], "parent": "body", "z": 6},
    {"name": "fuse", "poly": [[39, 21], [44, 21], [44, 25.5], [39, 25.5]], "colours": "any", "pivot": [40, 26], "parent": "arm", "z": 5},
    {"name": "flask", "poly": [[34, 29.5], [46, 29.5], [46, 36], [34, 36]], "colours": "any", "pivot": [37, 29], "parent": "arm", "z": 5},
    {"name": "arm", "keep_cols": 2, "poly": [[33.5, 25.5], [45, 25.5], [45, 29.5], [33.5, 29.5]], "colours": "any", "pivot": [33, 27], "parent": "body", "z": 4},
    {"name": "body", "poly": None, "pivot": [31, 37], "parent": None, "z": 1},
]


def ensure_src() -> None:
    if not SRC.exists():
        Image.open(SHIP / "wl_grenadier_r43.png").convert("RGBA").crop((0, 0, CELL[0], CELL[1])).save(SRC)
    for b, c, p in ((41, 15, HURT_SRC), (42, 12, KNEEL_SRC), (42, 24, DOWN_SRC)):
        if not p.exists():
            q = next((ROOT / "proofs/r55/a/batches").glob(f"{b}_*/cand_{c:02d}.png"))
            Image.open(q).save(p)


def pose(lean=0.0, bdx=0.0, bdy=0.0, head=0.0, arm=0.0, adx=0.0, ady=0.0, lb=0.0, lf=0.0, thrown=False, smear=0) -> dict:
    """lean: + forward about the hips; arm: + swings the hand down / back (clockwise), - up / over; thrown: the flask and fuse have left the hand."""
    def r(a, dx=0.0, dy=0.0):
        return {"rot": a, "dx": dx, "dy": dy}
    g = {"body": r(lean, bdx, bdy), "head": {"rot": head}, "arm": r(arm, adx, ady), "leg_b": r(lb), "leg_f": r(lf), "_smear": smear}
    if thrown:
        g["flask"] = {"dx": 500}
        g["fuse"] = {"dx": 500}
    return g


GUARD = pose()
SPIT_TELL = [
    pose(lean=1, bdy=-1, head=2, arm=-15),                       # 0 the other way first: the flask lifts
    pose(lean=-3, bdy=0, head=-2, arm=35, lb=3),                  # 1 the arm swings down
    pose(lean=-8, bdx=-1, bdy=1, head=-5, arm=85, lb=6, lf=-3),   # 2 back past the hip (second take: a deeper sit-back, the arm further behind)
    pose(lean=-11, bdx=-2, bdy=2, head=-6, arm=118, lb=8, lf=-4),  # 3 behind him, low
    pose(lean=-13, bdx=-2, bdy=3, head=-7, arm=132, lb=9, lf=-5),  # 4 the freeze
    pose(lean=-13, bdx=-2, bdy=4, head=-7, arm=134, lb=9, lf=-5),  # 5 a 1 px sink
]
SPIT_TELL_H = [3, 5, 5, 5, 11, 3]
SPIT_ATK = [
    pose(lean=2, bdy=1, head=0, arm=40, lb=3, lf=-4, smear=1),            # 0 the swing comes through
    pose(lean=11, bdx=2, head=5, arm=-65, lb=-3, lf=-7, thrown=True, smear=2),  # 1 the release: up and forward, the flask gone
    pose(lean=12, bdx=2, head=6, arm=-85, lb=-4, lf=-7, thrown=True),      # 2 the follow-through
]
SPIT_ATK_H = [3, 3, 4]
SPIT_REC = [
    pose(lean=11, bdx=2, head=5, arm=-82, lb=-4, lf=-7, thrown=True),
    pose(lean=7, bdx=1, head=3, arm=-50, lb=-2, lf=-4, thrown=True),
    pose(lean=2, head=1, arm=-10, lb=-1, lf=-2, thrown=True),
    pose(lean=0, head=0, arm=10),                                         # a new flask from the bandolier
    GUARD,
]
SPIT_REC_H = [6, 5, 5, 5, 5]
LOB_TELL = [
    pose(lean=3, bdy=1, head=3, arm=25, lb=2),                            # 0 the other way first: it crouches, the flask drops
    pose(lean=-2, bdy=0, head=-2, arm=-50, lb=-2),                        # 1 the arm comes up
    pose(lean=-5, bdx=-1, bdy=-1, head=-4, arm=-95, ady=-2, lb=-4, lf=3),  # 2 up past the helmet
    pose(lean=-8, bdx=-2, bdy=-1, head=-6, arm=-118, ady=-3, lb=-5, lf=4),  # 3 the flask held high over the helmet
    pose(lean=-10, bdx=-2, bdy=-1, head=-7, arm=-128, ady=-3, lb=-6, lf=5),  # 4 the freeze, the flask up and back
    pose(lean=-10, bdx=-2, bdy=0, head=-7, arm=-130, ady=-3, lb=-6, lf=5),   # 5 a 1 px sink
]
LOB_TELL_H = [3, 5, 5, 5, 11, 3]
LOB_ATK = [
    pose(lean=2, bdy=0, head=-2, arm=-80, ady=-2, lb=-2, lf=2, smear=1),          # 0 the whip over the top
    pose(lean=14, bdx=2, bdy=1, head=8, arm=-15, lb=2, lf=-6, thrown=True, smear=2),  # 1 the release, high
    pose(lean=18, bdx=2, bdy=2, head=10, arm=30, lb=3, lf=-8, thrown=True),       # 2 folded over the follow-through
]
LOB_ATK_H = [3, 3, 4]
LOB_REC = [
    pose(lean=18, bdx=2, bdy=2, head=10, arm=32, lb=3, lf=-8, thrown=True),       # the end pose: bent over, empty-handed (the punish window)
    pose(lean=17, bdx=2, bdy=3, head=11, arm=34, lb=3, lf=-8, thrown=True),       # it sags 1 px
    pose(lean=13, bdx=2, bdy=2, head=7, arm=24, lb=2, lf=-6, thrown=True),        # it starts to rise
    pose(lean=9, bdx=1, bdy=1, head=4, arm=16, lb=1, lf=-4, thrown=True),
    pose(lean=5, bdx=1, head=2, arm=10, lf=-2, thrown=True),
    pose(lean=2, head=1, arm=6),                                                  # a new flask
    GUARD,
]
LOB_REC_H = [8, 7, 5, 5, 5, 5, 5]  # 40


def rig(frames: list[dict]) -> dict:
    return {"source": str(SRC.relative_to(ROOT)).replace("\\", "/"), "keep_source_colours": True, "ground": 43, "parts": PARTS, "frames": frames}


def smear(im: Image.Image, level: int, over: bool) -> Image.Image:
    """A solid pale arc behind the throwing hand (2 rows): under the body, never a dotted line, never gold or crimson."""
    if not level:
        return im
    f = ck.Frame(im)
    a = np.array(im)[..., 3] > 0
    ys, xs = np.where(a)
    hx = int(xs.max()) if not over else int(xs.max()) - 2
    hy = int(ys.min()) + (6 if over else 14)
    n = 6 if level == 1 else 9
    for k in range(n):
        x = hx - 2 - k
        y = hy + (k * k) // (8 if over else -12 if False else 10)
        f.put(x, y, SMEAR[0] if k < n // 2 else SMEAR[1], under=True)
        if k < n - 3:
            f.put(x, y + 1, SMEAR[1], under=True)
    return f.done()


def bake_clip(frames: list[dict], tag: str, over: bool = False):
    res = bake55.bake(rig(frames), PROOF / "work" / tag)
    return [smear(im, int(p.get("_smear", 0)), over) for (im, _, _), p in zip(res, frames)], [o for _, o, _ in res], [k for _, _, k in res]


def place(png: Path, cx: float, dx: int = 0, dy: int = 0) -> Image.Image:
    a = np.array(Image.open(png).convert("RGBA"))
    ref = np.array(Image.open(SRC).convert("RGBA"))
    # the lead (01:33): the kneeling / face-down drawings came out darker and greyer than his standing body: match their mean brightness and
    # saturation to his idle before the snap onto his own ramp (no colour pop as he drops)
    def stats(x):
        m = x[..., 3] > 127
        rgb = x[m][:, :3].astype(float)
        return rgb.mean(), (rgb.max(1) - rgb.min(1)).mean()
    (lum_a, sat_a), (lum_r, sat_r) = stats(a), stats(ref)
    rgb = a[..., :3].astype(float)
    grey = rgb.mean(-1, keepdims=True)
    rgb = grey + (rgb - grey) * min(1.6, max(1.0, sat_r / max(1.0, sat_a)))
    rgb = rgb * min(1.4, max(1.0, lum_r / max(1.0, lum_a)))
    a[..., :3] = np.clip(rgb, 0, 255).astype(np.uint8)
    a = t.own_colours(a, ref)
    ys, xs = np.where(a[..., 3] > 0)
    piece = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    out = np.zeros((CELL[1], CELL[0], 4), dtype=np.uint8)
    x0 = int(round(cx - piece.shape[1] / 2)) + dx
    y0 = 43 - piece.shape[0] + 1 + dy
    sx0, sy0 = max(0, -x0), max(0, -y0)
    x0c, y0c = max(0, x0), max(0, y0)
    h = min(piece.shape[0] - sy0, CELL[1] - y0c)
    w = min(piece.shape[1] - sx0, CELL[0] - x0c)
    out[y0c:y0c + h, x0c:x0c + w] = piece[sy0:sy0 + h, sx0:sx0 + w]
    return Image.fromarray(out)


def clips() -> tuple[dict, dict]:
    ensure_src()
    ck.use_source_colours(SRC)
    out = {
        "spit_tell_r55": bake_clip(SPIT_TELL, "st")[0], "spit_attack_r55": bake_clip(SPIT_ATK, "sa")[0], "spit_recover_r55": bake_clip(SPIT_REC, "sr")[0],
        "heat_lob_tell_r55": bake_clip(LOB_TELL, "lt", True)[0], "heat_lob_attack_r55": bake_clip(LOB_ATK, "la", True)[0], "heat_lob_recover_r55": bake_clip(LOB_REC, "lr", True)[0],
    }
    reel = bake_clip([pose(lean=-5, head=-4, arm=10), pose(lean=-2, head=-2, arm=4)], "reel")[0]
    out["hurt_r55"] = [place(HURT_SRC, 31, -1), place(HURT_SRC, 31, -2), place(HURT_SRC, 31, -2, 1)] + reel
    out["death_r55"] = [place(HURT_SRC, 31, -2), place(KNEEL_SRC, 32), place(KNEEL_SRC, 32, 0, 1), place(DOWN_SRC, 31)]
    meta = {
        "spit_tell_r55": {"holds": SPIT_TELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 4},
        "spit_attack_r55": {"holds": SPIT_ATK_H, "fps": 10, "loop": False, "raw": True},
        "spit_recover_r55": {"holds": SPIT_REC_H, "fps": 10, "loop": False, "raw": True},
        "heat_lob_tell_r55": {"holds": LOB_TELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 4},
        "heat_lob_attack_r55": {"holds": LOB_ATK_H, "fps": 10, "loop": False, "raw": True},
        "heat_lob_recover_r55": {"holds": LOB_REC_H, "fps": 10, "loop": False, "raw": True},
        "hurt_r55": {"holds": [3, 5, 6, 6, 6], "fps": 12, "loop": False, "raw": True, "loop_from": 3},
        "death_r55": {"holds": [4, 6, 8, 12], "fps": 8, "loop": False, "raw": True},
    }
    for k, v in meta.items():
        assert len(v["holds"]) == len(out[k]), k
    return out, meta


def write_sheet() -> None:
    from trim import trim_sheet
    out, meta = clips()
    ck.contact_sheet(out, PROOF / "grenadier_r55_3x.png", PROOF / "grenadier_r55_sil_3x.png", scale=4, holds={k: v["holds"] for k, v in meta.items()})
    xclips, xcell, xanchor = trim_sheet(out, ANCHOR)
    entry = ck.write_extra_sheet(SHIP / "wl_grenadier_r43_r55.png", xclips, xcell, xanchor, meta)
    entry["_about"] = ("Run 55 lane A: tools/r55a/grenadier55.py (method ii: the rig on the R43 drawing; hurt / death ONE drawn pose each, batches 41 c15, 42 c12 / c24); "
                       "loaded by EnemyArt only while R55Scope.enemy_anim(). The spit is an underarm toss, the heat lob an overarm heave")
    (SHIP / "wl_grenadier_r43_r55.json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)
    print("wrote", SHIP / "wl_grenadier_r43_r55.png", xcell, xanchor, {k: len(v) for k, v in out.items()})


if __name__ == "__main__":
    if "--write" in sys.argv:
        write_sheet()
    else:
        o, m = clips()
        ck.contact_sheet(o, PROOF / "grenadier_r55_3x.png", None, scale=4, holds={k: v["holds"] for k, v in m.items()})
