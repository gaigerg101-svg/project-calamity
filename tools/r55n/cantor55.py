"""Run 55 lane N: the Rime Cantor (docs/goal54/ENEMY_ATTACKS.md "Run 55"; data/enemies/r55/cantor_r55.json) on a rig of rigid parts.
The ONE kept body is PixelLab N03 candidate 1 (the lead's GO, 23:38), cut by tools/r55n/cantor_cut55.py into: plate (the robe), head (the hood),
back arm (sleeve + open hand), front arm (the wide sleeve), crook (staff + hook + the gripping hand), lantern (hangs from the hook; COLD at rest,
the LIT lantern = PixelLab inpaint N07 seed 5571, shown only from the gold tell's tick 12 to the release). The robe's back panel behind the back
arm is PixelLab inpaint N10 seed 5581 (its front side was rejected: it painted a second hanging sleeve).
Hurt = the key drawing N04 c13; death = N05's ordered fall c3 -> c4 -> c5 -> c7 -> c9 -> c11 -> c12 -> c13 -> c15 at 3-4 ticks a drawing (lanterns cold). Bake = tools/r55n/bake55.py.
python tools/r55n/cantor55.py [--write]  ->  assets/enemies/cantor_r55/cantor_r55.png (+ cantor_atk_r55.png, cantor_r55.json)
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r45m"))
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
from bake55 import bake_layers, world_point  # noqa: E402
from cantor_cut55 import COLD, cut  # noqa: E402
from trim import trim_sheet  # noqa: E402

W = ROOT / "proofs/r55/n/work/cantor"
LIT = ROOT / "tools/r55n/cantor_lantern_lit_n07.png"      # N07 seed 5571 (the whole 64x64 inpaint result; only the lantern box is used)
BACKPANEL = ROOT / "tools/r55n/cantor_plate_n10.png"      # N10 seed 5581 (only its pixels left of x 30 are used: the robe's back panel)
DIE_RUN = [3, 4, 5, 7, 9, 11, 12, 13, 15]   # the lead (00:12): N05 came out as an ORDERED fall in one drawing style: the whole run, 3-4 ticks a drawing
KEYS = {"hurt": ROOT / "tools/r55n/cantor_hurt_n04c13.png", "hb": ROOT / "tools/r55n/cantor_hurtback_n16c11.png",
        "pa": ROOT / "tools/r55n/cantor_parried_n24c5.png",   # N24 c5: its own mote home: reeling, arms flung, open
        **{f"d{i}": ROOT / f"tools/r55n/cantor_die_n05c{i}.png" for i in DIE_RUN}}
OUT = ROOT / "assets/enemies/cantor_r55"
PROOF = ROOT / "proofs/r55/n/cantor"
CELL = (112, 84)
OFF = (24, 18)
GROUND = OFF[1] + 62
ARM_HI = ROOT / "tools/r55n/cantor_arm_hi_n14.png"          # N14 seed 5601: the raised arm drawn in context on the HIGH pose (kept)
ARM_HI_MASK = ROOT / "tools/r55n/cantor_arm_hi_n14_mask.png"
HEM_PLATE = ROOT / "tools/r55n/cantor_plate_n25.png"   # N25: the dark under-robe painted in under the pale hem (kept seed)
HEM_CUT = ROOT / "tools/r55n/cantor_hem_cut.png"        # the pale hem itself (cut from N03 c1 by the N25 input script)
PIV = {"hem": (28.0, 46.0), "plate": (30.0, 61.0), "head": (33.0, 19.0), "back_arm": (26.0, 27.0), "front_arm": (39.0, 26.0), "crook": (47.0, 29.0),
       "lantern": (57.0, 14.0), "key": (32.0, 61.0), "arm_hi": (32.0, 61.0)}
PARENT = {"hem": "plate", "head": "plate", "back_arm": "plate", "front_arm": "plate", "crook": "front_arm", "lantern": "crook"}
Z = {"back_arm": -1, "plate": 0, "hem": 0, "head": 1, "lantern": 2, "crook": 3, "front_arm": 4, "arm_hi": 4, "key": 5}


def _cell(lay: np.ndarray) -> np.ndarray:
    c = np.zeros((CELL[1], CELL[0], 4), np.uint8)
    c[OFF[1]:OFF[1] + lay.shape[0], OFF[0]:OFF[0] + lay.shape[1]] = lay
    return c


def _cold(a: np.ndarray) -> np.ndarray:
    a = a.copy()
    for y, x in zip(*np.where(a[..., 3] > 0)):
        c = tuple(int(v) for v in a[y, x, :3])
        if c in COLD:
            a[y, x, :3] = COLD[c]
    return a


def _warm_to_cold_any(a: np.ndarray, box: tuple[int, int, int, int]) -> np.ndarray:
    """A key drawing's lantern (its own warm pixels inside `box`) -> the cold ramp: gold means parry only."""
    a = a.copy()
    x0, y0, x1, y1 = box
    for y in range(max(0, y0), min(a.shape[0], y1)):
        for x in range(max(0, x0), min(a.shape[1], x1)):
            if a[y, x, 3] == 0:
                continue
            r, g, b = (int(v) for v in a[y, x, :3])
            if r > b + 20 and r > 90:   # a warm (flame) pixel
                lum = (r + g + b) // 3
                a[y, x, :3] = (0x55, 0x73, 0x89) if lum > 140 else (0x3C, 0x4F, 0x64)
    return a


def layers() -> dict[str, np.ndarray]:
    L = cut()
    plate = L["plate"].copy()
    bp = np.array(Image.open(BACKPANEL).convert("RGBA"))
    yy, xx = np.mgrid[0:64, 0:64]
    take = (bp[..., 3] > 0) & (plate[..., 3] == 0) & (xx < 30) & (L["head"][..., 3] == 0)
    plate[take] = bp[take]
    lit_src = np.array(Image.open(LIT).convert("RGBA"))
    lit = np.zeros_like(lit_src)
    lm = L["lantern"][..., 3] > 0
    box = np.zeros((64, 64), bool)
    box[14:25, 52:62] = True
    lit[box & (lit_src[..., 3] > 0)] = lit_src[box & (lit_src[..., 3] > 0)]
    if HEM_PLATE.exists() and HEM_CUT.exists():   # the hem as its own part: the plate takes N25's under-robe where the hem hung
        hp = np.array(Image.open(HEM_PLATE).convert("RGBA"))
        hem = np.array(Image.open(HEM_CUT).convert("RGBA"))
        hm = hem[..., 3] > 0
        plate[hm] = 0
        fill = hm & (hp[..., 3] > 0)
        plate[fill] = hp[fill]
    else:
        hem = np.zeros_like(plate)
    out = {"hem": hem, "plate": plate, "head": L["head"], "back_arm": L["back_arm"], "front_arm": L["front_arm"], "crook": L["crook"],
           "lantern": L["lantern_cold"], "lantern@lit": lit if lit[..., 3].any() else L["lantern"]}
    del lm
    for k, p in KEYS.items():
        a = np.array(Image.open(p).convert("RGBA"))
        out["key@" + k] = _warm_to_cold_any(a, (0, 0, 64, 64))
    out["key"] = np.zeros((64, 64, 4), np.uint8)
    cells = {k: _cell(v) for k, v in out.items()}
    # the raised arm (N14): drawn on the baked HIGH frame (cell coordinates, after that frame's ground shift): moved back by the shift so the bake
    # puts it where it was drawn
    a = np.array(Image.open(ARM_HI).convert("RGBA"))
    m = np.array(Image.open(ARM_HI_MASK).convert("L")) > 127
    arm = np.zeros_like(a)
    arm[m & (a[..., 3] > 0)] = a[m & (a[..., 3] > 0)]
    cells["arm_hi"] = np.zeros_like(arm)
    cells["arm_hi@hi"] = np.roll(arm, -HIGH_SHIFT, axis=0)
    a2 = np.array(Image.open(ROOT / "tools/r55n/cantor_arm_hk_n18.png").convert("RGBA"))   # N18 seed 5612: the arm swung down for the hook
    m2 = np.array(Image.open(ROOT / "tools/r55n/cantor_arm_hk_n18_mask.png").convert("L")) > 127
    arm2 = np.zeros_like(a2)
    arm2[m2 & (a2[..., 3] > 0)] = a2[m2 & (a2[..., 3] > 0)]
    cells["arm_hi@hk"] = np.roll(arm2, -HOOK_SHIFT, axis=0)
    return cells


HOOK_SHIFT = -3   # the ground shift of the HOOK_DOWN pose's bake (the N18 input)
HIGH_SHIFT = -1   # the ground shift of the HIGH pose's bake (tools/r55n: the N14 input was that bake): measured, asserted in main()


def P(p: tuple[float, float]) -> list[float]:
    return [p[0] + OFF[0], p[1] + OFF[1]]


PARTS = [{"name": n, "pivot": P(PIV[n]), "parent": PARENT.get(n), "z": Z[n]} for n in Z]


def pose(body=(0.0, 0.0, 0.0), head=0.0, back=0.0, arm=0.0, crook=0.0, swing=0.0, lit=False, key: str = "", armhi: str = "", hem: float | None = None) -> dict:
    """body = (rot, dx, dy) of the robe about the feet (+rot leans forward); arm = the front sleeve about the shoulder (- raises it); crook = the
    staff about the hand, relative to the arm (+ tips the hook forward); swing = the lantern's own lag about the hook (it hangs: its world angle is
    kept near 0 plus this swing); lit = the gold lantern; key = a drawn key pose (hurt / death) shown alone."""
    if key:
        fr = {n: {"hide": True} for n in Z}
        fr["key"] = {"img": key}
        return fr
    crook_world = body[0] + arm + crook
    return {"plate": {"rot": body[0], "dx": body[1], "dy": body[2]}, "hem": {"rot": -0.6 * body[0] if hem is None else hem}, "head": {"rot": head}, "back_arm": {"rot": back},
            "front_arm": {"rot": arm, "hide": armhi != ""}, "arm_hi": {"hide": armhi == "", "img": armhi or None},
            "crook": {"rot": crook}, "lantern": {"rot": -crook_world + swing, "img": "lit" if lit else None}, "key": {"hide": True}}


def P_(**kw) -> dict:
    base = {"body": (0.0, 0.0, 0.0), "head": 0.0, "back": 0.0, "arm": 0.0, "crook": 0.0, "swing": 0.0}
    base.update(kw)
    return base


def lerp(a: dict, b: dict, t: float) -> dict:
    out = {}
    for k in a:
        if isinstance(a[k], bool) or isinstance(a[k], str):
            out[k] = a[k]
        elif isinstance(a[k], (int, float)):
            out[k] = a[k] + (b[k] - a[k]) * t
        else:
            out[k] = tuple(x + (y - x) * t for x, y in zip(a[k], b[k]))
    return out


def ease(t: float) -> float:
    return t * t * (3 - 2 * t)


def tween(a: dict, b: dict, ts: list[float], **extra) -> list[dict]:
    return [{**lerp(a, b, ease(t)), **extra} for t in ts]


REST = P_()
IDLE = [{**P_(body=(0.6 * math.sin(i / 8 * 2 * math.pi), 0, 0), head=1.2 * math.sin(i / 8 * 2 * math.pi + 1.0), arm=-1.5 * math.sin(i / 8 * 2 * math.pi),
           swing=5 * math.sin(i / 8 * 2 * math.pi - 1.2), back=2 * math.sin(i / 8 * 2 * math.pi + 2.0)), "hem": 2.5 * math.sin(i / 8 * 2 * math.pi - 1.6)} for i in range(8)]
IDLE_H = [4] * 8
WALK = [P_(body=(1.5 + 1.2 * math.sin(i / 8 * 2 * math.pi), 0, round(abs(math.sin(i / 8 * 2 * math.pi)))), head=-1.5 * math.sin(i / 8 * 2 * math.pi),
           arm=-6 * math.sin(i / 8 * 2 * math.pi), crook=5 * math.sin(i / 8 * 2 * math.pi), swing=9 * math.sin(i / 8 * 2 * math.pi - 1.4),
           back=5 * math.sin(i / 8 * 2 * math.pi + math.pi), hem=4.0 * math.sin(i / 8 * 2 * math.pi - 1.4)) for i in range(8)]
WALK_H = [4] * 8

# --- the gold mote: the crook dips forward first (the anticipation the other way), then rises OVERHEAD, tipped back, the lantern swung behind the
#     hood and LIT gold from the tell's tick 12; the strike snaps it forward (the mote leaves from the lantern); the recovery lowers it
DIP = P_(body=(3, 0, 0), head=3, arm=8, crook=10, swing=-6, back=-4)
HIGH = P_(body=(-6, -1, 0), head=-6, arm=-78, crook=58, swing=14, back=10)      # the hand above the hood, the crook tipped back
SNAP = P_(body=(7, 1, 0), head=5, arm=-30, crook=52, swing=-26, back=-10)       # the crook snapped forward, the lantern flung ahead
LOW = P_(body=(9, 2, 1), head=7, arm=-8, crook=36, swing=-12, back=-12)         # over-reached: the punish window
MOTE_TELL = (tween(REST, DIP, [0.5, 1.0]) + [{**lerp(DIP, HIGH, 0.35), "lit": False}]
             + [{**x, "lit": True} for x in tween(DIP, HIGH, [0.55, 0.75, 0.9, 0.97])] + [{**HIGH, "lit": True, "swing": 18, "armhi": "hi"}, {**HIGH, "lit": True, "armhi": "hi"}])
MOTE_TELL_H = [4, 4, 4, 4, 4, 4, 4, 3, 11]   # 42; gold from tick 12 (drawing 3 on)
MOTE_STRIKE = [{**lerp(HIGH, SNAP, 0.6), "lit": True}, {**SNAP, "lit": False}]
MOTE_STRIKE_H = [3, 1]                          # plays 2, 2
MOTE_RECOVER = [LOW] + tween(LOW, REST, [0.25, 0.45, 0.65, 0.82, 0.94, 1.0])
MOTE_RECOVER_H = [11, 5, 4, 4, 4, 3, 3]         # 34

# --- the crook hook (red, close): the crook drawn back low behind (the hook tipped back, the body leaning away), then swung over and down
#     in front at knee height (a sickle sweep), the recovery drags it back up
HOOK_BACK = P_(body=(-8, -2, 0), head=-6, arm=12, crook=-38, swing=20, back=12)
HOOK_DOWN = P_(body=(10, 3, 1), head=6, arm=-20, crook=108, swing=-40, back=-14)
HOOK_TELL = tween(REST, HOOK_BACK, [0.25, 0.5, 0.75, 0.92, 1.0]) + [{**HOOK_BACK, "swing": 26}]
HOOK_TELL_H = [5, 5, 5, 5, 5, 11]              # 36 (Run 55 balance: a first-met close blow a first-timer can read)
HOOK_STRIKE = [lerp(HOOK_BACK, HOOK_DOWN, 0.55), {**HOOK_DOWN, "armhi": "hk"}]
HOOK_STRIKE_H = [3, 1]                          # plays 2, 2
HOOK_RECOVER = [{**HOOK_DOWN, "armhi": "hk"}] + tween(HOOK_DOWN, REST, [0.35, 0.65, 0.88, 1.0])
HOOK_RECOVER_H = [10, 4, 4, 4, 4]               # 26

# --- hurt: the drawn recoil (N04 c13), then the rig eases back; death: the drawn fall N05 c4 -> c7 -> c11 -> c14
HURT = [P_(key="hurt"), P_(body=(-5, -1, 0), head=-6, arm=-6, crook=-6, swing=12, back=10), P_(body=(-2, 0, 0), head=-2, arm=-2, crook=-2, swing=6, back=4)]
HURT_H = [6, 4, 4]
HURT_BACK = [P_(key="hb"), P_(body=(5, 1, 0), head=6, arm=4, crook=4, swing=-12, back=-10), P_(body=(2, 0, 0), head=2, arm=2, crook=2, swing=-6, back=-4)]
HURT_BACK_H = [6, 4, 4]
REEL = P_(body=(-8, -2, 0), head=-10, arm=-14, crook=-16, swing=22, back=16)
PARRIED = [P_(key="pa"), REEL, lerp(REEL, REST, 0.4), REEL]
PARRIED_H = [10, 8, 6, 6]
DEATH = [P_(key=f"d{i}") for i in DIE_RUN]
DEATH_H = [4, 4, 3, 4, 4, 3, 4, 4, 8]

ATTACK_CLIPS = [("mote_tell", MOTE_TELL, MOTE_TELL_H), ("mote_strike", MOTE_STRIKE, MOTE_STRIKE_H), ("mote_recover", MOTE_RECOVER, MOTE_RECOVER_H),
                ("hook_tell", HOOK_TELL, HOOK_TELL_H), ("hook_strike", HOOK_STRIKE, HOOK_STRIKE_H), ("hook_recover", HOOK_RECOVER, HOOK_RECOVER_H),
                ("hurt", HURT, HURT_H), ("hurt_back", HURT_BACK, HURT_BACK_H), ("parried", PARRIED, PARRIED_H), ("death", DEATH, DEATH_H)]
BASE_CLIPS = [("idle", IDLE, IDLE_H), ("walk", WALK, WALK_H)]
GOLD_CLIPS = ("mote_tell", "mote_strike")
TICKS = {"mote_tell": 42, "mote_strike": 4, "mote_recover": 34, "hook_tell": 36, "hook_strike": 4, "hook_recover": 26}

HOT, CORE, TAIL = (0xFF, 0x5A, 0x5A), (0xFF, 0x3B, 0x2F), (0xE0, 0x31, 0x4A)
HOOK_TIP = (54.0, 6.0)    # the hook's outer curve (body coordinates)
LANTERN_C = (57.0, 19.0)  # the lantern's glass


def F(d: dict) -> dict:
    return pose(**{k: d[k] for k in ("body", "head", "back", "arm", "crook", "swing")}, lit=bool(d.get("lit", False)), key=str(d.get("key", "")),
                armhi=str(d.get("armhi", "")), hem=d.get("hem"))


def _put(a: np.ndarray, x: float, y: float, col: tuple[int, int, int]) -> None:
    xi, yi = int(round(x)), int(round(y))
    if 0 <= xi < a.shape[1] and 0 <= yi < a.shape[0] and a[yi, xi, 3] == 0:
        a[yi, xi] = (*col, 255)


def arc(a: np.ndarray, c: tuple[float, float], r: float, a0: float, a1: float, width: int) -> None:
    """A smear arc about c (the hand), radius r, from angle a0 to a1 (deg, screen): thick and hot at a1 (the blow's end), thin at a0."""
    n = int(abs(a1 - a0) * r / 30) + 8
    for i in range(n + 1):
        t = i / n
        ang = math.radians(a0 + (a1 - a0) * t)
        w = max(1, int(round(width * t)))
        for k in range(w):
            rr = r - k
            col = HOT if (k == 0 and t > 0.5) else (CORE if t > 0.3 else TAIL)
            _put(a, c[0] + rr * math.cos(ang), c[1] + rr * math.sin(ang), col)


def dress(out: dict, frames: dict, shifts: dict) -> None:
    """The smears: the mote's crook snap (gold in game: the mote attack is a gold beat, EnemyArt.r54_gold_tex swaps the crimson ramp) and the
    hook's sickle arc at knee height (red)."""
    for clip, first, last, width in (("mote_strike", HIGH, SNAP, 4), ("hook_strike", HOOK_BACK, HOOK_DOWN, 4)):
        arrs = [np.array(im) for im in out[clip]]
        for i, im in enumerate(arrs):
            fr = frames[clip][i]
            sh = shifts[clip][i]
            hand = world_point(PARTS, fr, "crook", tuple(P(PIV["crook"])))
            tip = world_point(PARTS, fr, "crook", tuple(P(HOOK_TIP)))
            hx, hy = hand[0], hand[1] + sh
            ang_now = math.degrees(math.atan2(tip[1] + sh - hy, tip[0] - hx))
            r = math.hypot(tip[0] - hx, tip[1] + sh - hy)
            sweep = 70 if i == 0 else 45
            arc(im, (hx, hy), r, ang_now - sweep, ang_now, width if i == 0 else width - 1)
        out[clip] = [Image.fromarray(x) for x in arrs]


def bake_all() -> dict[str, list[Image.Image]]:
    L = layers()
    groups = BASE_CLIPS + ATTACK_CLIPS
    frames: list[dict] = []
    names: list[str] = []
    for nm, fl, _h in groups:
        frames += [F(d) for d in fl]
        names += [nm] * len(fl)
    sh: list[int] = []
    baked = bake_layers(L, PARTS, frames, ground=GROUND, shifts=sh)
    out = {n: [] for n, _f, _h in groups}
    fr_by = {n: [] for n, _f, _h in groups}
    sh_by = {n: [] for n, _f, _h in groups}
    for nm, im, fr, s_ in zip(names, baked, frames, sh):
        out[nm].append(Image.fromarray(im))
        fr_by[nm].append(fr)
        sh_by[nm].append(s_)
    dress(out, fr_by, sh_by)
    return out


def shot_point() -> tuple[int, int]:
    """Where the mote leaves (the lantern at the strike's first drawing), relative to the feet anchor: data "shot_at"."""
    fr = F(MOTE_STRIKE[0])
    p = world_point(PARTS, fr, "lantern", tuple(P(LANTERN_C)))
    return int(round(p[0] - (OFF[0] + 32))), int(round(p[1] - GROUND))


def main() -> None:
    write = "--write" in sys.argv
    for nm, fl, h in BASE_CLIPS + ATTACK_CLIPS:
        assert len(fl) == len(h), nm
        if nm in TICKS:
            assert sum(h) == TICKS[nm], (nm, sum(h), TICKS[nm])
        assert max(h) <= 11 and h[0] >= 3 or nm in ("idle", "walk", "parried"), (nm, h)
    out = bake_all()
    holds = {n: h for n, _f, h in BASE_CLIPS + ATTACK_CLIPS}
    PROOF.mkdir(parents=True, exist_ok=True)
    ck.contact_sheet(out, PROOF / "cantor_r55_3x.png", PROOF / "cantor_r55_sil_3x.png", scale=3, holds=holds)
    for nm, frs in out.items():
        print(f"{nm:14s} {len(frs)} drawings, ticks {sum(holds[nm])}, longest hold {max(holds[nm])}")
    print("shot_at", shot_point())
    if write:
        OUT.mkdir(parents=True, exist_ok=True)
        anchor = (OFF[0] + 32, GROUND)
        bclips, bcell, banchor = trim_sheet({k: out[k] for k, _f, _h in BASE_CLIPS}, anchor)
        base = ck.write_extra_sheet(OUT / "cantor_r55.png", bclips, bcell, banchor, {"idle": {"holds": IDLE_H, "fps": 15, "loop": True, "raw": True},
                                                                                    "walk": {"holds": WALK_H, "fps": 15, "loop": True, "raw": True}})
        # the parry tell's drawings (the lantern lit in the parry gold) sit in their own sheet, named for it (tools/r29/checks.py "gold-reserve":
        # gold pixels only in a sheet whose name says parry / gold); everything else in the attack sheet
        gold = [c for c in ATTACK_CLIPS if c[0] in GOLD_CLIPS]
        rest = [c for c in ATTACK_CLIPS if c[0] not in GOLD_CLIPS]
        xclips, xcell, xanchor = trim_sheet({k: out[k] for k, _f, _h in rest}, anchor)
        extra = ck.write_extra_sheet(OUT / "cantor_atk_r55.png", xclips, xcell, xanchor,
                                     {k: {"holds": h, "fps": 10, "loop": False, "raw": True} for k, _f, h in rest})
        gclips, gcell, ganchor = trim_sheet({k: out[k] for k, _f, _h in gold}, anchor)
        extra_g = ck.write_extra_sheet(OUT / "cantor_gold_r55.png", gclips, gcell, ganchor,
                                       {k: {"holds": h, "fps": 10, "loop": False, "raw": True} for k, _f, h in gold})
        js = {"cell": base["cell"], "anchor": base["anchor"], "clips": base["clips"], "extra": [extra, extra_g],
              "_about": "Run 55 lane N: tools/r55n/cantor55.py (the Rime Cantor on a rig of rigid parts: PixelLab N03 c1 body, N07 lit lantern, N10 back panel, N04 / N05 key drawings)"}
        (OUT / "cantor_r55.json").write_text(json.dumps(js, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("wrote", OUT)


if __name__ == "__main__":
    main()
