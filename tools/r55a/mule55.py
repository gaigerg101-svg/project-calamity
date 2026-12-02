"""Run 55 lane A: the Wasteland Mule on method (ii) (pinned 23:46): a rig on its ONE approved drawing (the R43 idle drawing 0), the fore legs as NEW
drawn rigid parts (batch 30 seed 1: ONE in-context image, each fore leg cut at the knee into upper / lower so it can tuck), the open-mouth head a part swap
(cut from batch 31 c02, ONE from-style drawing of the rear), hurt and death ONE drawn pose each (batches 32 c03, 33 c09 / c13) moved rigidly.
The slam (data/enemies/wl_mule.json: tell 44 / active 8 / recover 46, unchanged) as its own tell / strike / recovery:
  slam_tell_r55    8 drawings = 44: the head dips (the other way first), the hind legs gather, the front rises ~36 degrees about the hind hip with
                   the fore legs tucked, the open-mouth head at the top, a freeze (11), a 1 px lift
  slam_attack_r55  3 = 8: the crash down (the hooves' streaks), the impact (fore legs straight, head down), the stomp crouch
  slam_recover_r55 9 = 46: the end pose 14 ticks (head low, armour down: the punish cue), then it rises evenly and shakes its head
python tools/r55a/mule55.py [--write]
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
import trooper55 as t  # noqa: E402  (own_colours)

SHIP = ROOT / "assets/enemies/wl_mule_r43"
SRC = HERE / "src" / "mule_idle.png"
PROOF = ROOT / "proofs/r55/a/mule"
CELL = (86, 88)
ANCHOR = (44, 86)
GROUND = 82
LEG_SRC = HERE / "src" / "mule_legs_b30s1.png"     # batch 30 seed 1
OPEN_SRC = HERE / "src" / "mule_rear_b31c02.png"   # batch 31 candidate 2
HURT_SRC = HERE / "src" / "mule_hurt_b32c03.png"
KNEEL_SRC = HERE / "src" / "mule_kneel_b33c09.png"
DOWN_SRC = HERE / "src" / "mule_down_b33c13.png"
DUST = [(0x75, 0x64, 0x6f), (0x4a, 0x41, 0x66)]  # the ash grey of its own hide ramp (the snap keeps them: global palette)

PARTS = [
    {"name": "hind_n", "keep_top": 3, "poly": [[15, 61], [28.5, 61], [28.5, 84], [15, 84]], "colours": "any", "pivot": [24, 62], "parent": None, "z": 2},
    {"name": "hind_f", "keep_top": 3, "poly": [[28.5, 63], [41, 63], [41, 84], [28.5, 84]], "colours": "any", "pivot": [34, 63], "parent": None, "z": 0},
    {"name": "fore_n", "keep_top": 3, "poly": [[43, 63], [52.5, 63], [52.5, 84], [43, 84]], "colours": "any", "pivot": [48, 63], "parent": "body", "z": 2},
    {"name": "fore_f", "keep_top": 3, "poly": [[52.5, 62], [61, 62], [61, 84], [52.5, 84]], "colours": "any", "pivot": [55, 62], "parent": "body", "z": 0},
    {"name": "head", "keep_cols": 3, "poly": [[56, 30], [80, 30], [80, 67], [61, 67], [56, 56]], "colours": "any", "pivot": [58, 50], "parent": "body", "z": 3},
    {"name": "body", "poly": None, "pivot": [28, 60], "parent": None, "z": 1},
]
# the drawn fore legs (batch 30 s1: part 1 = the near fore, part 3 = the far fore), cut at the knee; placed once over the old fore legs
FLEGS = {"fu_n": ((73, 59, 85, 74), "fore_n"), "fl_n": ((73, 75, 85, 90), "fore_n"), "fu_f": ((117, 61, 128, 75), "fore_f"), "fl_f": ((117, 76, 128, 90), "fore_f")}


def ensure_src() -> None:
    if not SRC.exists():
        Image.open(SHIP / "wl_mule_r43.png").convert("RGBA").crop((0, 0, CELL[0], CELL[1])).save(SRC)
    for b, c, p in ((30, 1, LEG_SRC), (31, 2, OPEN_SRC), (32, 3, HURT_SRC), (33, 9, KNEEL_SRC), (33, 13, DOWN_SRC)):
        if not p.exists():
            q = next((ROOT / "proofs/r55/a/batches").glob(f"{b}_*/cand_{c:02d}.png"))
            Image.open(q).save(p)


def leg_layers() -> dict[str, tuple[str, tuple[float, float]]]:
    """Each drawn fore-leg piece on the cell: its hoof bottom on the old leg's hoof bottom, centred on the old leg; returns path + its top-centre (pivot)."""
    src = np.array(Image.open(LEG_SRC).convert("RGBA"))
    ref = np.array(Image.open(SRC).convert("RGBA"))
    out: dict = {}
    for side in ("n", "f"):
        old = "fore_" + side
        poly = next(p for p in PARTS if p["name"] == old)["poly"]
        ocx = (poly[0][0] + poly[1][0]) / 2.0
        (ux0, uy0, ux1, uy1), _ = FLEGS["fu_" + side]
        (lx0, ly0, lx1, ly1), _ = FLEGS["fl_" + side]
        dx = int(round(ocx - (ux0 + ux1) / 2.0))
        dy = GROUND - ly1
        for nm, (x0, y0, x1, y1) in (("fu_" + side, (ux0, uy0, ux1, uy1)), ("fl_" + side, (lx0, ly0, lx1, ly1))):
            lay = np.zeros_like(ref)
            piece = t.own_colours(src[y0:y1 + 1, x0:x1 + 1], ref)
            lay[y0 + dy:y1 + 1 + dy, x0 + dx:x1 + 1 + dx] = piece
            p = HERE / "parts" / f"mule_{nm}.png"
            p.parent.mkdir(parents=True, exist_ok=True)
            Image.fromarray(lay).save(p)
            out[nm] = (str(p.relative_to(ROOT)).replace("\\", "/"), ((x0 + x1) / 2.0 + dx, y0 + dy + 1))
    return out


def parts() -> list[dict]:
    lp = leg_layers()
    base = []
    for p in PARTS:
        q = dict(p)
        if q["name"] in ("fore_n", "fore_f"):
            q["drop"] = [q["name"]]
        base.append(q)
    return base + [
        {"name": "fu_f", "layer": lp["fu_f"][0], "poly": None, "pivot": list(lp["fu_f"][1]), "parent": "body", "z": 0},
        {"name": "fl_f", "layer": lp["fl_f"][0], "poly": None, "pivot": list(lp["fl_f"][1]), "parent": "fu_f", "z": 0},
        {"name": "fu_n", "layer": lp["fu_n"][0], "poly": None, "pivot": list(lp["fu_n"][1]), "parent": "body", "z": 2},
        {"name": "fl_n", "layer": lp["fl_n"][0], "poly": None, "pivot": list(lp["fl_n"][1]), "parent": "fu_n", "z": 2},
    ]


def pose(body=0.0, bdx=0.0, bdy=0.0, head=0.0, fn=0.0, fnk=0.0, ff=0.0, ffk=0.0, hn=0.0, hf=0.0, dust=0) -> dict:
    """body = rotation about the hind hip (- = the front rises); fn / ff = the fore upper legs about the shoulder, fnk / ffk the knee (+ folds the hoof back);
    hn / hf the hind legs about the hip (planted: they lean, the hooves slide <= 2 px)."""
    def r(a, dx=0.0, dy=0.0):
        return {"rot": a, "dx": dx, "dy": dy}
    return {"body": r(body, bdx, bdy), "head": {"rot": head}, "fu_n": r(fn), "fl_n": r(fnk), "fu_f": r(ff), "fl_f": r(ffk),
            "hind_n": r(hn, bdx * 0.3), "hind_f": r(hf, bdx * 0.3), "_dust": dust}


GUARD = pose()
TELL = [
    pose(body=3, head=8, fn=-4, ff=-3),                                                     # 0 the other way first: the head dips, the weight forward
    pose(body=1, bdx=-1, head=4, fn=-2, ff=-2, hn=4, hf=3),                                 # 1 the weight goes back onto the hind legs
    pose(body=-8, bdx=-2, head=-6, fn=20, fnk=-30, ff=16, ffk=-24, hn=8, hf=6),             # 2 the front lifts
    pose(body=-18, bdx=-2, head=-12, fn=40, fnk=-60, ff=34, ffk=-50, hn=10, hf=8),          # 3
    pose(body=-27, bdx=-3, head=-16, fn=55, fnk=-85, ff=48, ffk=-72, hn=12, hf=10),         # 4
    pose(body=-33, bdx=-3, head=-18, fn=62, fnk=-95, ff=56, ffk=-84, hn=13, hf=11),         # 5 near the top
    pose(body=-36, bdx=-3, head=-20, fn=66, fnk=-100, ff=60, ffk=-90, hn=14, hf=12),        # 6 the top: the freeze
    pose(body=-37, bdx=-3, bdy=-1, head=-21, fn=67, fnk=-102, ff=61, ffk=-92, hn=14, hf=12),  # 7 a 1 px lift
]
TELL_H = [4, 5, 5, 5, 5, 5, 11, 4]  # 44
STRIKE = [
    pose(body=-14, bdx=-1, head=-6, fn=24, fnk=-20, ff=20, ffk=-16, hn=8, hf=6, dust=1),    # 0 the crash down
    pose(body=8, bdx=2, bdy=2, head=22, fn=-10, ff=-8, hn=-2, hf=-2, dust=2),              # 1 the impact: the hooves stamp, the head driven down
    pose(body=7, bdx=2, bdy=3, head=20, fn=-12, fnk=8, ff=-10, ffk=6, hn=-1, hf=-1, dust=1),  # 2 the stomp crouch
]
STRIKE_H = [3, 3, 2]  # 8
RECOVER = [
    pose(body=6, bdx=2, bdy=3, head=20, fn=-10, fnk=6, ff=-8, ffk=4),                       # the end pose: head low, open (the punish cue)
    pose(body=6, bdx=2, bdy=3, head=22, fn=-10, fnk=6, ff=-8, ffk=4),                       # its head sags 1 px
    pose(body=4, bdx=1, bdy=2, head=12, fn=-6, fnk=4, ff=-5, ffk=3),                        # it starts to rise
    pose(body=3, bdx=1, bdy=1, head=6, fn=-4, fnk=2, ff=-3, ffk=2),
    pose(body=2, bdy=1, head=-6, fn=-2, ff=-2),                                              # a head shake
    pose(body=1, head=6, fn=-1, ff=-1),
    pose(body=0, head=-4),
    pose(body=0, head=2),
    GUARD,
]
RECOVER_H = [8, 6, 5, 5, 5, 5, 4, 4, 4]  # 46


def rig(frames: list[dict], parts_: list[dict]) -> dict:
    return {"source": str(SRC.relative_to(ROOT)).replace("\\", "/"), "keep_source_colours": True, "ground": GROUND, "parts": parts_, "frames": frames}


def dress(im: Image.Image, level: int) -> Image.Image:
    """Dust kicked out at the fore hooves on the crash / impact (solid 1-2 px clods, the ground's brown, never crimson or gold)."""
    if not level:
        return im
    f = ck.Frame(im)
    a = np.array(im)[..., 3] > 0
    ys, xs = np.where(a)
    gy = int(ys.max())
    fx = int(xs[ys >= gy - 2].max())
    # two solid clods thrown forward and up from the hoof (2 x 2 / 3 x 2 blocks; never a dotted line)
    blocks = [(3, -2, 2), (7, -4, 3)] if level == 1 else [(2, -1, 3), (6, -4, 3), (11, -6, 2), (-6, -2, 2)]
    for bx, by, w in blocks:
        for xx in range(w):
            for yy in range(2):
                f.put(fx + bx + xx, gy + by + yy, DUST[(xx + yy) % 2], under=True)
    return f.done()


def bake_clip(frames: list[dict], P: list[dict], tag: str):
    res = bake55.bake(rig(frames, P), PROOF / "work" / tag)
    ims = [dress(im, int(p.get("_dust", 0))) for (im, _, _), p in zip(res, frames)]
    return ims, [o for _, o, _ in res], [k for _, _, k in res]


def main() -> None:
    import still55
    ensure_src()
    ck.use_source_colours(SRC)
    P = parts()
    a = bake_clip(TELL, P, "tell")
    b = bake_clip(STRIKE, P, "strike")
    c = bake_clip(RECOVER, P, "rec")
    idle = Image.open(SRC).convert("RGBA")
    clips = {"idle": [idle], "slam_tell_r55": a[0], "slam_attack_r55": b[0], "slam_recover_r55": c[0]}
    ck.contact_sheet(clips, PROOF / "mule_v1_3x.png", None, scale=3, holds={"slam_tell_r55": TELL_H, "slam_attack_r55": STRIKE_H, "slam_recover_r55": RECOVER_H})
    print("still:", still55.still(a[0] + b[0] + c[0], a[1] + b[1] + c[1], a[2] + b[2] + c[2], [p["name"] for p in P]))


if __name__ == "__main__":
    main()


# ---- the open-mouth head (a part swap at the rear's top and the impact), hurt / death ONE drawn pose each, the sheet
OPEN_BOX = (36, 0, 58, 22)   # batch 31 c02: the head + the top of the neck
OPEN_NECK = (40, 18)         # its neck point in that drawing


def open_layer() -> tuple[str, list[float]]:
    src = np.array(Image.open(OPEN_SRC).convert("RGBA"))
    ref = np.array(Image.open(SRC).convert("RGBA"))
    x0, y0, x1, y1 = OPEN_BOX
    piece = t.own_colours(src[y0:y1 + 1, x0:x1 + 1], ref)
    lay = np.zeros_like(ref)
    px, py = 58, 50  # the closed head's pivot (the neck)
    dx, dy = px - OPEN_NECK[0], py - OPEN_NECK[1]
    lay[y0 + dy:y1 + 1 + dy, x0 + dx:x1 + 1 + dx] = piece
    p = HERE / "parts" / "mule_head_open.png"
    Image.fromarray(lay).save(p)
    return str(p.relative_to(ROOT)).replace("\\", "/"), [float(px), float(py)]


def parts2() -> list[dict]:
    P = parts()
    lp, piv = open_layer()
    return P + [{"name": "head_open", "layer": lp, "poly": None, "pivot": piv, "parent": "body", "z": 3}]


def opened(fr: dict, extra: float = 0.0) -> dict:
    """The open-mouth head instead of the closed one: drawn level (its own drawing is level), so it cancels the body's tilt."""
    g = dict(fr)
    g["head"] = {"rot": 0, "dx": 500, "dy": 0}
    g["head_open"] = {"rot": -float(fr["body"]["rot"]) + extra, "dx": 0, "dy": 0}
    return g


def closed(fr: dict) -> dict:
    g = dict(fr)
    g["head_open"] = {"rot": 0, "dx": 500, "dy": 0}
    return g


def place(png: Path, cx: float, dx: int = 0, dy: int = 0) -> Image.Image:
    a = np.array(Image.open(png).convert("RGBA"))
    ref = np.array(Image.open(SRC).convert("RGBA"))
    a = t.own_colours(a, ref)
    ys, xs = np.where(a[..., 3] > 0)
    piece = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    out = np.zeros((CELL[1], CELL[0], 4), dtype=np.uint8)
    x0 = int(round(cx - piece.shape[1] / 2)) + dx
    y0 = GROUND - piece.shape[0] + 1 + dy
    sx0, sy0 = max(0, -x0), max(0, -y0)
    x0c, y0c = max(0, x0), max(0, y0)
    h = min(piece.shape[0] - sy0, CELL[1] - y0c)
    w = min(piece.shape[1] - sx0, CELL[0] - x0c)
    out[y0c:y0c + h, x0c:x0c + w] = piece[sy0:sy0 + h, sx0:sx0 + w]
    return Image.fromarray(out)


def clips() -> tuple[dict, dict]:
    ensure_src()
    ck.use_source_colours(SRC)
    P = parts2()
    tell = [closed(f) for f in TELL[:5]] + [opened(f) for f in TELL[5:]]
    strike = [closed(STRIKE[0]), opened(STRIKE[1], 10), closed(STRIKE[2])]
    rec = [closed(f) for f in RECOVER]
    b = lambda fr, tag: bake_clip(fr, P, tag)[0]  # noqa: E731
    out = {"slam_tell_r55": b(tell, "w_tell"), "slam_attack_r55": b(strike, "w_strike"), "slam_recover_r55": b(rec, "w_rec")}
    reel = b([closed(pose(body=-4, head=-10, fn=6, ff=4)), closed(pose(body=-2, head=-4, fn=3, ff=2))], "w_reel")
    out["hurt_r55"] = [place(HURT_SRC, 44, -1), place(HURT_SRC, 44, -2), place(HURT_SRC, 44, -2, 1)] + reel
    guard = b([closed(GUARD)], "w_guard")[0]
    # OxCarrier collapses on drawings top+1.. of "rear" (top = n // 2) at 6 ticks each and lies on the last: 5 guards (never shown) + hurt, kneel, down
    # the last drawing: the SAME kneeling drawing (its own scale and blanket: the lead 01:03, the lying candidate was ~70 % and a simpler blanket)
    # sunk onto its folded legs: the lowest rows (the shins under it) cut off and the body set down on the ground line
    kneel = np.array(place(KNEEL_SRC, 46))
    ys = np.where(kneel[..., 3] > 0)[0]
    cut = 7
    lying = np.zeros_like(kneel)
    lying[cut:ys.max() + 1] = kneel[:ys.max() + 1 - cut]
    lying[ys.max() + 1 - 0:] = 0
    out["collapse_r55"] = [guard] * 5 + [place(HURT_SRC, 44, -2), place(KNEEL_SRC, 46), Image.fromarray(lying)]
    meta = {
        "slam_tell_r55": {"holds": TELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 6},
        "slam_attack_r55": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
        "slam_recover_r55": {"holds": RECOVER_H, "fps": 10, "loop": False, "raw": True},
        "hurt_r55": {"holds": [3, 5, 6, 6, 6], "fps": 12, "loop": False, "raw": True, "loop_from": 3},
        "collapse_r55": {"holds": [6] * 8, "fps": 10, "loop": False},
    }
    assert sum(TELL_H) == 44 and sum(STRIKE_H) == 8 and sum(RECOVER_H) == 46
    return out, meta


def write_sheet() -> None:
    from trim import trim_sheet
    out, meta = clips()
    ck.contact_sheet(out, PROOF / "mule_r55_3x.png", PROOF / "mule_r55_sil_3x.png", scale=3, holds={k: v["holds"] for k, v in meta.items()})
    xclips, xcell, xanchor = trim_sheet(out, ANCHOR)
    entry = ck.write_extra_sheet(SHIP / "wl_mule_r43_r55.png", xclips, xcell, xanchor, meta)
    entry["aliases"] = {"rear": "collapse_r55"}
    entry["_about"] = ("Run 55 lane A: tools/r55a/mule55.py (method ii: the rig on the R43 drawing + drawn fore legs, batch 30 s1, and the open-mouth head, batch 31 c02, "
                       "as a part swap; hurt / death ONE drawn pose each, batches 32 c03, 33 c09 / c13); loaded by EnemyArt only while R55Scope.enemy_anim(). "
                       "aliases: OxCarrier's collapse reads 'rear' when it dies (the slam itself plays slam_*_r55)")
    (SHIP / "wl_mule_r43_r55.json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)
    print("wrote", SHIP / "wl_mule_r43_r55.png", xcell, xanchor, {k: len(v) for k, v in out.items()})


if __name__ == "__main__" and "--write" in sys.argv:
    write_sheet()
