"""Run 55 lane A: the Trooper on method (ii) as pinned (23:46): the rig on his R43 drawing + NEW drawn rigid legs (batch 20 seed 1: ONE in-context
image, each leg cut at the knee into thigh / shin + boot, mapped onto his own colours, placed once), the greatcoat skirt its own part that swings back,
the rifle + hands its own part. Poses: (iv)'s strike as the POSING REFERENCE (the back leg long, the torso low and forward, the rifle fully out).
Imported by trooper55.py (the sheet writer) and bakeoff55.py."""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import trooper55 as t  # noqa: E402

LEG_SRC = HERE / "src" / "trooper_legs_b20s1.png"
# name: (source box x0, y0, x1, y1 inclusive, placed dx, dy)
LEGS = {
    "fthigh": ((71, 40, 81, 46), -32, 6), "fshin": ((71, 47, 81, 60), -32, 6),    # the near leg, straight (part 2)
    "bthigh": ((110, 40, 121, 46), -86, 6), "bshin": ((110, 47, 121, 60), -86, 6),  # the far leg, straight (part 4), in shadow
}
PIV = {"fthigh": (76 - 32, 41 + 6), "fshin": (76 - 32, 47 + 6), "bthigh": (115 - 86, 41 + 6), "bshin": (115 - 86, 47 + 6)}


def layers() -> dict[str, str]:
    src = np.array(Image.open(LEG_SRC).convert("RGBA"))
    ref = np.array(Image.open(t.SRC).convert("RGBA"))
    out = {}
    for nm, ((x0, y0, x1, y1), dx, dy) in LEGS.items():
        lay = np.zeros((t.CELL[1], t.CELL[0], 4), dtype=np.uint8)
        piece = t.own_colours(src[y0:y1 + 1, x0:x1 + 1], ref)
        lay[y0 + dy:y1 + 1 + dy, x0 + dx:x1 + 1 + dx] = piece
        p = HERE / "parts" / f"trooper2_{nm}.png"
        p.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(lay).save(p)
        out[nm] = str(p.relative_to(ROOT)).replace("\\", "/")
    return out


def parts() -> list[dict]:
    lp = layers()
    base = []
    for p in t.PARTS:
        q = dict(p)
        if q["name"] in ("bfoot", "ffoot"):
            q["drop"] = [q["name"]]
        if q["name"] == "skirt":
            q["z"] = 1
        base.append(q)
    return base + [
        {"name": "bthigh", "layer": lp["bthigh"], "poly": None, "pivot": list(PIV["bthigh"]), "parent": None, "z": -3},
        {"name": "bshin", "layer": lp["bshin"], "poly": None, "pivot": list(PIV["bshin"]), "parent": "bthigh", "z": -3},
        {"name": "fthigh", "layer": lp["fthigh"], "poly": None, "pivot": list(PIV["fthigh"]), "parent": None, "z": -2},
        {"name": "fshin", "layer": lp["fshin"], "poly": None, "pivot": list(PIV["fshin"]), "parent": "fthigh", "z": -2},
    ]


def pose(lean=0.0, bdx=0.0, bdy=0.0, head=0.0, rifle=0.0, rdx=0.0, rdy=0.0, skirt=0.0, fh=0.0, fk=0.0, bh=0.0, bk=0.0, fdx=0.0, bdx2=0.0, smear=0) -> dict:
    """lean = the body's rotation about the hips (+ forward); rifle = its rotation relative to the body (so -lean keeps it level); skirt = the coat's swing
    (- = the hem goes forward, + = back); fh / bh = thigh rotation about the hip (- swings the foot forward), fk / bk = the knee; fdx / bdx2 = a foot's step."""
    def r(a, dx=0.0, dy=0.0):
        return {"rot": a, "dx": dx, "dy": dy}
    return {"body": r(lean, bdx, bdy), "head": {"rot": head}, "rifle": r(rifle, rdx, rdy), "skirt": r(skirt, bdx, bdy),
            "fthigh": r(fh, bdx + fdx, bdy), "fshin": r(fk), "bthigh": r(bh, bdx + bdx2, bdy), "bshin": r(bk), "_smear": smear}


GUARD = pose()
TELL = [
    pose(lean=-3, bdy=-1, head=-2, rifle=-4),                                                   # 0 the other way first: up, the blade tips up
    pose(lean=-6, bdx=-1, head=-3, rifle=2, rdx=-2, skirt=2, fh=4, bh=4),                       # 1 drawing back
    pose(lean=-9, bdx=-2, bdy=1, head=-4, rifle=6, rdx=-4, rdy=1, skirt=4, fh=8, fk=-4, bh=8),   # 2 sinking
    pose(lean=-11, bdx=-3, bdy=2, head=-4, rifle=9, rdx=-5, rdy=1, skirt=5, fh=12, fk=-8, bh=10, bk=-2),   # 3
    pose(lean=-12, bdx=-4, bdy=3, head=-3, rifle=11, rdx=-6, rdy=2, skirt=6, fh=14, fk=-10, bh=12, bk=-3),  # 4 the blade levelled low at the hip
    pose(lean=-13, bdx=-4, bdy=3, head=-2, rifle=12, rdx=-6, rdy=2, skirt=6, fh=15, fk=-11, bh=12, bk=-3),  # 5 the coiled freeze
    pose(lean=-13, bdx=-4, bdy=4, head=-2, rifle=12, rdx=-7, rdy=3, skirt=6, fh=15, fk=-11, bh=12, bk=-3),  # 6 a 1 px tremble
]
STRIKE = [
    pose(lean=14, bdx=4, bdy=2, head=6, rifle=-14, rdx=2, skirt=4, fh=-22, fk=18, bh=30, bk=-4, fdx=3, smear=1),           # 0 the launch
    pose(lean=26, bdx=7, bdy=4, head=12, rifle=-26, rdx=4, rdy=-1, skirt=7, fh=-38, fk=34, bh=52, bk=-6, fdx=5, smear=2),  # 1 full extension
    pose(lean=24, bdx=7, bdy=4, head=11, rifle=-24, rdx=4, rdy=-1, skirt=7, fh=-36, fk=32, bh=50, bk=-6, fdx=5),           # 2 the extension as it travels
]
STRAIN_A = STRIKE[2]
STRAIN_B = pose(lean=23, bdx=7, bdy=5, head=10, rifle=-23, rdx=3, skirt=6, fh=-35, fk=31, bh=49, bk=-5, fdx=5)
RECOVER = [
    STRAIN_A, STRAIN_B, STRAIN_A, STRAIN_B, STRAIN_A,                                                                      # the deep lunge held: the punish window
    pose(lean=15, bdx=5, bdy=3, head=6, rifle=-12, rdx=1, skirt=4, fh=-24, fk=20, bh=34, bk=-4, fdx=4),                   # it pulls the rifle back
    pose(lean=6, bdx=3, bdy=2, head=2, rifle=-3, skirt=4, fh=-12, fk=10, bh=18, bk=-2, fdx=2),                            # rising, the back foot drawn in
    pose(lean=-4, bdx=1, bdy=1, head=-2, rifle=2, skirt=-2, fh=-4, fk=2, bh=6, fdx=1),                                    # over-settling back
    pose(lean=-1, head=-1, rifle=1, skirt=-1, fh=-1, bh=1),                                                               # settle
    GUARD,
]

# ---- the vent rise (rise_stab: tell 40 / active 64 / recover 54): the rifle levelled straight UP, a hop into the heat, carried up, the fall and the open landing
RTELL = [
    pose(lean=2, bdy=0, head=2, rifle=6),                                                       # 0 the other way first: the blade dips
    pose(lean=-2, bdy=1, head=-3, rifle=-30, rdx=-3, rdy=-2, fh=4, bh=4),                       # 1 the rifle swings up
    pose(lean=-4, bdy=2, head=-6, rifle=-60, rdx=-5, rdy=-4, skirt=2, fh=8, fk=-6, bh=6),       # 2
    pose(lean=-3, bdy=3, head=-8, rifle=-84, rdx=-6, rdy=-6, skirt=3, fh=12, fk=-10, bh=8, bk=-3),   # 3 straight up, sinking to hop
    pose(lean=-2, bdy=4, head=-9, rifle=-90, rdx=-6, rdy=-7, skirt=4, fh=14, fk=-12, bh=10, bk=-4),  # 4 the crouch (freeze)
    pose(lean=-2, bdy=4, head=-9, rifle=-90, rdx=-6, rdy=-8, skirt=4, fh=14, fk=-12, bh=10, bk=-4),  # 5 a 1 px tremble of the blade
]
RTELL_H = [4, 6, 6, 6, 9, 9]  # 40; the tail (4, 5) loops when a longer tell runs
RRISE = [  # carried up the column: legs hang, the coat flares, the blade overhead (looped every 16 ticks)
    {**pose(lean=0, head=-10, rifle=-90, rdx=-6, rdy=-8, skirt=-6, fh=-6, fk=8, bh=8, bk=6)},
    {**pose(lean=1, head=-9, rifle=-88, rdx=-6, rdy=-9, skirt=-9, fh=-8, fk=10, bh=10, bk=8)},
    {**pose(lean=0, head=-10, rifle=-90, rdx=-6, rdy=-8, skirt=-7, fh=-5, fk=7, bh=7, bk=5)},
    {**pose(lean=-1, head=-11, rifle=-92, rdx=-6, rdy=-9, skirt=-4, fh=-4, fk=6, bh=6, bk=4)},
]
RRISE_H = [4, 4, 4, 4]
RREC = [
    pose(lean=8, bdy=5, head=4, rifle=-60, rdx=-4, rdy=-4, skirt=4, fh=18, fk=-16, bh=14, bk=-8),   # 0 the landing: squashed, the blade falling forward
    pose(lean=10, bdy=5, head=5, rifle=-40, rdx=-3, rdy=-3, skirt=4, fh=18, fk=-16, bh=14, bk=-8),  # 1 open (the punish window)
    pose(lean=9, bdy=4, head=4, rifle=-30, rdx=-2, rdy=-2, skirt=3, fh=16, fk=-14, bh=12, bk=-6),
    pose(lean=7, bdy=4, head=3, rifle=-22, rdx=-2, rdy=-1, skirt=3, fh=14, fk=-12, bh=10, bk=-5),
    pose(lean=5, bdy=3, head=2, rifle=-14, rdx=-1, skirt=2, fh=10, fk=-8, bh=7, bk=-3),             # rising
    pose(lean=2, bdy=2, head=1, rifle=-6, skirt=1, fh=5, fk=-4, bh=3),
    pose(lean=-1, bdy=1, head=-1, rifle=1, fh=1),                                                    # over-settling
    GUARD,
]
RREC_H = [8, 6, 6, 6, 6, 6, 6, 10]  # 54

STRIKE_H = [3, 3, 6]  # 12 (E6: the first hold plays one tick short: 3 shows 2)


def place(png: Path, cx: float, dx: int = 0, dy: int = 0) -> Image.Image:
    """A whole drawn pose (ONE drawing) on the cell: its colours mapped onto the trooper's own, its lowest row on the ground line (66), its box centred on cx."""
    a = np.array(Image.open(png).convert("RGBA"))
    ref = np.array(Image.open(t.SRC).convert("RGBA"))
    a = t.own_colours(a, ref)
    ys, xs = np.where(a[..., 3] > 0)
    piece = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    out = np.zeros((t.CELL[1], t.CELL[0], 4), dtype=np.uint8)
    x0 = int(round(cx - piece.shape[1] / 2)) + dx
    y0 = 66 - piece.shape[0] + 1 + dy
    sx0, sy0 = max(0, -x0), max(0, -y0)
    x0c, y0c = max(0, x0), max(0, y0)
    h = min(piece.shape[0] - sy0, t.CELL[1] - y0c)
    w = min(piece.shape[1] - sx0, t.CELL[0] - x0c)
    out[y0c:y0c + h, x0c:x0c + w] = piece[sy0:sy0 + h, sx0:sx0 + w]
    return Image.fromarray(out)


SRC_DIR = HERE / "src"
HURT_F = SRC_DIR / "trooper_hurtF_b26c07.png"   # batch 26 candidate 7 (from style: his idle drawing)
HURT_B = SRC_DIR / "trooper_hurtB_b27c03.png"   # batch 27 candidate 3
KNEEL = SRC_DIR / "trooper_kneel_b28c07.png"    # batch 28 candidate 7
DOWN = SRC_DIR / "trooper_down_b29c07.png"      # batch 29 candidate 7


def clips() -> tuple[dict, dict]:
    import clipkit as ck
    t.ensure_src()
    ck.use_source_colours(t.SRC)
    P = parts()
    b = lambda fr, tag: t.bake_clip(fr, P, tag)[0]  # noqa: E731
    out = {
        "lunge_tell_r55": b(TELL2, "w_tell"), "lunge_attack_r55": b(STRIKE, "w_strike"), "lunge_recover_r55": b(RECOVER2, "w_rec"),
        "rise_stab_tell_r55": b(RTELL, "w_rtell"), "rise_stab_attack_r55": b(RRISE, "w_rrise"), "rise_stab_recover_r55": b(RREC, "w_rrec"),
    }
    reel_f = b([pose(lean=-6, head=-4, rifle=-10, rdx=-1, skirt=3), pose(lean=-3, head=-2, rifle=-5, skirt=1)], "w_reelf")
    reel_b = b([pose(lean=7, head=5, rifle=6, skirt=-3), pose(lean=3, head=2, rifle=3, skirt=-1)], "w_reelb")
    out["hurt_r55"] = [place(HURT_F, 36, -1), place(HURT_F, 36, -2), place(HURT_F, 36, -2, 1)] + reel_f
    out["hurt_back_r55"] = [place(HURT_B, 38, 1), place(HURT_B, 38, 2), place(HURT_B, 38, 2, 1)] + reel_b
    out["death_r55"] = [place(HURT_F, 36, -2), place(KNEEL, 38, 0), place(KNEEL, 38, 0, 1), place(DOWN, 36, 2)]
    meta = {
        "lunge_tell_r55": {"holds": TELL2_H, "fps": 10, "loop": False, "raw": True, "loop_from": 5},
        "lunge_attack_r55": {"holds": STRIKE_H, "fps": 10, "loop": False, "raw": True},
        "lunge_recover_r55": {"holds": RECOVER2_H, "fps": 10, "loop": False, "raw": True},
        "rise_stab_tell_r55": {"holds": RTELL_H, "fps": 10, "loop": False, "raw": True, "loop_from": 4},
        "rise_stab_attack_r55": {"holds": RRISE_H, "fps": 15, "loop": True, "raw": True, "loop_from": 0},
        "rise_stab_recover_r55": {"holds": RREC_H, "fps": 10, "loop": False, "raw": True},
        "hurt_r55": {"holds": [3, 5, 6, 6, 6], "fps": 12, "loop": False, "raw": True, "loop_from": 3},
        "hurt_back_r55": {"holds": [3, 5, 6, 6, 6], "fps": 12, "loop": False, "raw": True, "loop_from": 3},
        "death_r55": {"holds": [4, 6, 8, 12], "fps": 8, "loop": False, "raw": True},
    }
    for k, v in meta.items():
        assert len(v["holds"]) == len(out[k]), k
    assert sum(TELL2_H) == 36 and sum(STRIKE_H) == 12 and sum(RECOVER2_H) == 54 and sum(RTELL_H) == 40 and sum(RREC_H) == 54
    return out, meta


def write_sheet() -> None:
    import json
    import clipkit as ck
    sys.path.insert(0, str(ROOT / "tools" / "r52e"))
    from trim import trim_sheet
    out, meta = clips()
    holds = {k: v["holds"] for k, v in meta.items()}
    ck.contact_sheet(out, t.PROOF / "trooper_r55_3x.png", t.PROOF / "trooper_r55_sil_3x.png", scale=3, holds=holds)
    xclips, xcell, xanchor = trim_sheet(out, t.ANCHOR)
    entry = ck.write_extra_sheet(t.OUT / "wl_trooper_r43_r55.png", xclips, xcell, xanchor, meta)
    entry["_about"] = ("Run 55 lane A: tools/r55a/trooper_v2.py (method ii, pinned 23:46: the rig on the R43 drawing + drawn legs, batch 20 s1; hurt / death = "
                       "ONE drawn pose each, batches 26-29, moved rigidly); loaded by EnemyArt only while R55Scope.enemy_anim() (F2 WORLD > R55 ENEMY ANIM)")
    (t.OUT / "wl_trooper_r43_r55.json").write_text(json.dumps(entry, indent=1) + t.NL, encoding="utf-8", newline=t.NL)
    print("wrote", t.OUT / "wl_trooper_r43_r55.png", xcell, xanchor, {k: len(v) for k, v in out.items()})



# ---- polish (lead 00:27): the coil reads (the weight back onto the rear leg, the rifle drawn back 8-10 px, the butt past the hip, a freeze <= 11),
# and the recovery keeps the end pose ~15 ticks (the bait) then rises evenly (a new drawing every ~5 ticks)
def lerp(a: dict, b: dict, k: float) -> dict:
    out: dict = {}
    for key in set(a) | set(b):
        va, vb = a.get(key, {}), b.get(key, {})
        if key == "_smear":
            out[key] = 0
            continue
        out[key] = {f: round(float(va.get(f, 0.0)) * (1 - k) + float(vb.get(f, 0.0)) * k, 3) for f in ("rot", "dx", "dy")}
    return out


TELL2 = [
    pose(lean=-2, bdy=-1, head=-2, rifle=-5, rdx=1),                                                             # 0 the other way first: up, the tip lifts
    pose(lean=-6, bdx=-2, head=-3, rifle=-1, rdx=-3, skirt=2, fh=6, bh=-4, bk=4),                                # 1 the weight starts back
    pose(lean=-10, bdx=-4, bdy=1, head=-4, rifle=4, rdx=-6, rdy=1, skirt=4, fh=12, fk=-4, bh=-6, bk=8),          # 2 onto the rear leg, the rifle drawn in
    pose(lean=-14, bdx=-6, bdy=2, head=-5, rifle=8, rdx=-9, rdy=2, skirt=6, fh=18, fk=-8, bh=-8, bk=12),         # 3 the butt past the hip
    pose(lean=-16, bdx=-7, bdy=3, head=-5, rifle=10, rdx=-11, rdy=2, skirt=7, fh=22, fk=-12, bh=-9, bk=14),      # 4
    pose(lean=-17, bdx=-8, bdy=3, head=-4, rifle=11, rdx=-12, rdy=2, skirt=7, fh=24, fk=-14, bh=-10, bk=15),     # 5 the most coiled (the freeze)
    pose(lean=-15, bdx=-7, bdy=3, head=-3, rifle=9, rdx=-11, rdy=1, skirt=6, fh=22, fk=-12, bh=-8, bk=13),       # 6 the release: the weight starts forward
]
TELL2_H = [3, 4, 4, 5, 5, 11, 4]  # 36; a longer first coil loops (5, 6)
_END = STRAIN_A
RECOVER2 = [STRAIN_A, STRAIN_B] + [lerp(_END, GUARD, k) for k in (0.18, 0.34, 0.5, 0.64, 0.78, 0.9)] + [pose(lean=-1, head=-1, rifle=1, skirt=-1, fh=-1, bh=1), GUARD]
RECOVER2_H = [8, 7, 5, 5, 5, 5, 5, 5, 5, 4]  # 54: the end pose 15 ticks (the bait), then a new drawing every 4-5 ticks


if __name__ == "__main__":
    if "--write" in sys.argv:
        write_sheet()
