"""Run 55 lane N: the Wire Sapper (docs/goal54/ENEMY_ATTACKS.md "Run 55", the low crawler, silhouette A; data/enemies/r55/sapper_r55.json) on a
rig of rigid parts. The ONE kept body is PixelLab N08 candidate 0 (the lead's pick, 00:40), snapped onto the Wasteland trooper / grenadier
colours, cut by tools/r55n/sapper_cut55.py into: plate (coat + pack; the coat under the pole painted in by PixelLab inpaint N13 seed 5591),
head (helmet + gas mask), legs (the kicking boots), pole (the hooked trench pole). Hurt = N12 c2 (a key drawing), death = N12's ordered fall
(c2 -> c3 -> c4 -> c5 -> c6 -> c7 -> c15, 3-4 ticks a drawing), every key drawing snapped onto the same family colours.
python tools/r55n/sapper55.py [--write]  ->  assets/enemies/sapper_r55/sapper_r55.png (+ sapper_atk_r55.png, sapper_r55.json)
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
from sapper_cut55 import cut  # noqa: E402
from trim import trim_sheet  # noqa: E402

PLATE = ROOT / "tools/r55n/sapper_plate_n13.png"
DIE_RUN = [2, 3, 4, 5, 6, 7, 15]
KEYS = {"hurt": ROOT / "tools/r55n/sapper_die_n12c2.png", "hb": ROOT / "tools/r55n/sapper_hurtback_n17c4.png",
        "up": ROOT / "tools/r55n/sapper_sweeptell_n20c2.png",   # N20 c2: reared up on its knees, the pole raised back: the sweep tell's freeze
        "coil": ROOT / "tools/r55n/sapper_darttell_n27.png",     # N27 (an edit of the kept body): knees drawn up, the pole pulled back: the dart tell's freeze
 **{f"d{i}": ROOT / f"tools/r55n/sapper_die_n12c{i}.png" for i in DIE_RUN}}
FAMILY = [ROOT / "assets/enemies/wl_trooper_r43/wl_trooper_r43.png", ROOT / "assets/enemies/wl_grenadier_r43/wl_grenadier_r43.png"]
OUT = ROOT / "assets/enemies/sapper_r55"
PROOF = ROOT / "proofs/r55/n/sapper"
CELL = (124, 76)
OFF = (30, 12)
GROUND = OFF[1] + 47
ANCHOR_X = OFF[0] + 30
PIV = {"plate": (4.0, 45.0), "head": (36.0, 27.0), "legs": (10.0, 39.0), "pole": (8.0, 46.0), "key": (30.0, 47.0)}   # the coat rears about its boots, the pole about its butt on the floor
PARENT = {"head": "plate", "legs": "plate", "pole": "plate"}
Z = {"legs": -1, "plate": 0, "pole": 1, "head": 2, "key": 3}


def family() -> np.ndarray:
    cols: set[tuple[int, int, int]] = set()
    for p in FAMILY:
        a = np.array(Image.open(p).convert("RGBA"))
        for c in a[a[..., 3] > 0][:, :3]:
            r, g, b = (int(v) for v in c)
            if r > g + 50 and r > b + 30:   # the family's baked tell reds (crimson = danger) are never a body colour
                continue
            cols.add((r, g, b))
    return np.array(sorted(cols), dtype=np.int32)


def snap(a: np.ndarray, pal: np.ndarray) -> np.ndarray:
    a = a.copy()
    m = a[..., 3] > 0
    rgb = a[m][:, :3].astype(np.int32)
    d = ((rgb[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    a[m, :3] = pal[d.argmin(1)].astype(np.uint8)
    a[..., 3] = np.where(m, 255, 0)
    return a


def _cell(lay: np.ndarray) -> np.ndarray:
    c = np.zeros((CELL[1], CELL[0], 4), np.uint8)
    c[OFF[1]:OFF[1] + lay.shape[0], OFF[0]:OFF[0] + lay.shape[1]] = lay
    return c


def layers() -> dict[str, np.ndarray]:
    pal = family()
    L = cut()
    plate_src = snap(np.array(Image.open(PLATE).convert("RGBA")), pal)
    plate = L["plate"].copy()
    take = (plate_src[..., 3] > 0) & (plate[..., 3] == 0) & (L["head"][..., 3] == 0) & (L["legs"][..., 3] == 0)
    plate[take] = plate_src[take]
    out = {"plate": plate, "head": L["head"], "legs": L["legs"], "pole": L["pole"]}
    for k, p in KEYS.items():
        out["key@" + k] = snap(np.array(Image.open(p).convert("RGBA")), pal)
    out["key"] = np.zeros_like(plate)
    return {k: _cell(v) for k, v in out.items()}


def P(p: tuple[float, float]) -> list[float]:
    return [p[0] + OFF[0], p[1] + OFF[1]]


PARTS = [{"name": n, "pivot": P(PIV[n]), "parent": PARENT.get(n), "z": Z[n]} for n in Z]


def pose(body=(0.0, 0.0, 0.0), head=0.0, legs=0.0, pole=0.0, pole_d=(0.0, 0.0), key: str = "") -> dict:
    """body = (rot, dx, dy) of the coat about the hips (- rears the front up); head about the neck; legs about the hips (+ kicks them up);
    pole about the front hand (- lifts the hook, + drives it down / forward); pole_d = the pole pushed along (a jab, a reach)."""
    if key:
        fr = {n: {"hide": True} for n in Z}
        fr["key"] = {"img": key}
        return fr
    return {"plate": {"rot": body[0], "dx": body[1], "dy": body[2]}, "head": {"rot": head}, "legs": {"rot": legs},
            "pole": {"rot": pole, "dx": pole_d[0], "dy": pole_d[1]}, "key": {"hide": True}}


def P_(**kw) -> dict:
    base = {"body": (0.0, 0.0, 0.0), "head": 0.0, "legs": 0.0, "pole": 0.0, "pole_d": (0.0, 0.0)}
    base.update(kw)
    return base


def lerp(a: dict, b: dict, t: float) -> dict:
    out = {}
    for k in a:
        if isinstance(a[k], str):
            out[k] = a[k]
        elif isinstance(a[k], (int, float)):
            out[k] = a[k] + (b[k] - a[k]) * t
        else:
            out[k] = tuple(x + (y - x) * t for x, y in zip(a[k], b[k]))
    return out


def ease(t: float) -> float:
    return t * t * (3 - 2 * t)


def tween(a: dict, b: dict, ts: list[float]) -> list[dict]:
    return [lerp(a, b, ease(t)) for t in ts]


REST = P_()
IDLE = [P_(body=(-1.2 * max(0.0, math.sin(i / 8 * 2 * math.pi)), 0.0, 0.0), head=1.5 * math.sin(i / 8 * 2 * math.pi + 0.8),
           legs=3 * math.sin(i / 8 * 2 * math.pi), pole=0.5 * math.sin(i / 8 * 2 * math.pi + 2.0)) for i in range(8)]
# the lead (03:31): brown on the brown trench, so the rest gets one readable beat every ~96 ticks: the helmet lifts and the head turns to look
# (2-3 px), then settles; the other 64 ticks breathe as before
LOOK = [P_(body=(-1.5, 0, 0), head=-6), P_(body=(-2.5, 0, 0), head=-11), P_(body=(-2.5, 0, 0), head=-12, legs=2), P_(body=(-2.5, 0, 0), head=-11, legs=2),
        P_(body=(-2.0, 0, 0), head=-9), P_(body=(-1.0, 0, 0), head=-5), P_(body=(-0.5, 0, 0), head=-2), P_()]
IDLE = IDLE + IDLE + LOOK
IDLE_H = [4] * 24
# the crawl: elbows and boots: the legs kick alternately, the coat heaves forward and settles, the pole drags along
WALK = [P_(body=(-2.0 * max(0.0, math.sin(i / 8 * 2 * math.pi)), 1.5 * math.sin(i / 8 * 2 * math.pi), 0.0),
           head=-2 * math.sin(i / 8 * 2 * math.pi), legs=14 * math.sin(i / 8 * 2 * math.pi + math.pi), pole=-0.5 * math.sin(i / 8 * 2 * math.pi),
           pole_d=(1.5 * math.sin(i / 8 * 2 * math.pi), 0.0)) for i in range(8)]
WALK_H = [4] * 8

# --- the low sweep (red; jump it): the hook dips forward first, then he rears up on his elbows and lifts the hook up and back; the strike drives
#     it down and forward flat along the floor (the smear lies ON the floor); the recovery lies flat, the pole dragged back
DIP = P_(body=(0, 1, 0), head=2, pole=2, legs=-4, pole_d=(2, 0))
REAR = P_(body=(-11, -2, 0), head=-8, pole=-5, legs=10, pole_d=(-3, 0))
FLAT = P_(body=(0, 3, 0), head=4, pole=1, legs=-6, pole_d=(10, 0))
SWEEP_TELL = tween(REST, DIP, [0.5, 1.0]) + tween(DIP, REAR, [0.3, 0.6, 0.85]) + [P_(key="up"), P_(key="up")]   # the freeze: the drawn rear-up (N20 c2)
SWEEP_TELL_H = [4, 4, 4, 4, 3, 4, 11]                 # 34
SWEEP_STRIKE = [lerp(REAR, FLAT, 0.55), FLAT, lerp(FLAT, REST, 0.1)]
SWEEP_STRIKE_H = [3, 2, 1]                             # 6 (plays 2, 2, 2)
SWEEP_RECOVER = [lerp(FLAT, REST, 0.1)] + tween(FLAT, REST, [0.3, 0.55, 0.75, 0.9, 1.0])
SWEEP_RECOVER_H = [10, 4, 4, 4, 4, 4]                  # 30

# --- the scuttle-lunge (red, close): he flattens and draws back (the boots bunch up), then darts forward with the pole jabbing at the shins
COIL = P_(body=(0, -4, 0), head=4, legs=22, pole=-1, pole_d=(-4, 0))
DART = P_(body=(-2, 6, 0), head=-3, legs=-12, pole=1, pole_d=(9, 0))
LUNGE_TELL = tween(REST, COIL, [0.25, 0.5, 0.75, 0.92]) + [P_(key="coil"), P_(key="coil")]   # the freeze: the drawn coil (N27)
LUNGE_TELL_H = [4, 4, 4, 4, 3, 11]                     # 30
LUNGE_STRIKE = [lerp(COIL, DART, 0.6), DART]
LUNGE_STRIKE_H = [3, 1]                                # 4
LUNGE_RECOVER = [DART] + tween(DART, REST, [0.35, 0.65, 0.9, 1.0])
LUNGE_RECOVER_H = [8, 4, 4, 4, 4]                      # 24

HURT = [P_(key="hurt"), P_(body=(-5, -1, 0), head=-5, legs=8, pole=-1), P_(body=(-2, 0, 0), head=-2, legs=3, pole=0)]
HURT_H = [6, 4, 4]
HURT_BACK = [P_(key="hb"), P_(body=(0, 2, 0), head=3, legs=-14, pole=0), P_(body=(0, 1, 0), head=1, legs=-6, pole=0)]
HURT_BACK_H = [6, 4, 4]
DEATH = [P_(key=f"d{i}") for i in DIE_RUN]
DEATH_H = [4, 4, 4, 4, 4, 4, 10]

ATTACK_CLIPS = [("sweep_tell", SWEEP_TELL, SWEEP_TELL_H), ("sweep_strike", SWEEP_STRIKE, SWEEP_STRIKE_H), ("sweep_recover", SWEEP_RECOVER, SWEEP_RECOVER_H),
                ("lunge_tell", LUNGE_TELL, LUNGE_TELL_H), ("lunge_strike", LUNGE_STRIKE, LUNGE_STRIKE_H), ("lunge_recover", LUNGE_RECOVER, LUNGE_RECOVER_H),
                ("hurt", HURT, HURT_H), ("hurt_back", HURT_BACK, HURT_BACK_H), ("death", DEATH, DEATH_H)]
BASE_CLIPS = [("idle", IDLE, IDLE_H), ("walk", WALK, WALK_H)]
TICKS = {"sweep_tell": 34, "sweep_strike": 6, "sweep_recover": 30, "lunge_tell": 30, "lunge_strike": 4, "lunge_recover": 24}
HOT, CORE, TAIL = (0xFF, 0x5A, 0x5A), (0xFF, 0x3B, 0x2F), (0xE0, 0x31, 0x4A)
HOOK = (58.0, 40.0)


def F(d: dict) -> dict:
    return pose(**{k: d[k] for k in ("body", "head", "legs", "pole", "pole_d")}, key=str(d.get("key", "")))


def _put(a: np.ndarray, x: float, y: float, col: tuple[int, int, int]) -> None:
    xi, yi = int(round(x)), int(round(y))
    if 0 <= xi < a.shape[1] and 0 <= yi < a.shape[0] and a[yi, xi, 3] == 0:
        a[yi, xi] = (*col, 255)


def floor_band(a: np.ndarray, x0: float, x1: float, y_floor: float, width_max: int) -> None:
    """The sweep's smear: a band lying on the floor from x0 to x1 (the hook's travel), thick and hot at the hook's end."""
    if x1 <= x0:
        return
    for xi in range(int(x0), int(x1) + 1):
        t = (xi - x0) / max(1.0, x1 - x0)
        w = 1 if t < 0.3 else (2 if t < 0.6 else width_max)
        for k in range(w):
            col = HOT if (k == w - 1 and t > 0.55) else (CORE if t > 0.3 else TAIL)
            _put(a, xi, y_floor - k, col)


def streak(a: np.ndarray, p0: tuple[float, float], p1: tuple[float, float], w: int) -> None:
    n = int(math.hypot(p1[0] - p0[0], p1[1] - p0[1]) * 2) + 1
    for i in range(n + 1):
        t = i / n
        x = p0[0] + (p1[0] - p0[0]) * t
        y = p0[1] + (p1[1] - p0[1]) * t
        for k in range(-(w // 2), w - w // 2):
            _put(a, x, y + k, HOT if t > 0.6 else (CORE if t > 0.3 else TAIL))


def dress(out: dict, frames: dict, shifts: dict) -> None:
    arrs = [np.array(im) for im in out["sweep_strike"]]
    hx_back = world_point(PARTS, F(REAR), "pole", tuple(P(HOOK)))[0]
    for i, im in enumerate(arrs):
        hk = world_point(PARTS, frames["sweep_strike"][i], "pole", tuple(P(HOOK)))
        floor_band(im, min(hx_back, hk[0] - 30), hk[0] - 1, GROUND - 1, 3 if i < 2 else 2)
    out["sweep_strike"] = [Image.fromarray(x) for x in arrs]
    arrs = [np.array(im) for im in out["lunge_strike"]]
    for i, im in enumerate(arrs):
        hk = world_point(PARTS, frames["lunge_strike"][i], "pole", tuple(P(HOOK)))
        y = hk[1] + shifts["lunge_strike"][i]
        streak(im, (hk[0] - 22, y), (hk[0] - 2, y), 3)
    out["lunge_strike"] = [Image.fromarray(x) for x in arrs]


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


def main() -> None:
    write = "--write" in sys.argv
    for nm, fl, h in BASE_CLIPS + ATTACK_CLIPS:
        assert len(fl) == len(h), nm
        if nm in TICKS:
            assert sum(h) == TICKS[nm], (nm, sum(h), TICKS[nm])
        assert max(h) <= 11 and h[0] >= 3 or nm in ("idle", "walk"), (nm, h)
    out = bake_all()
    holds = {n: h for n, _f, h in BASE_CLIPS + ATTACK_CLIPS}
    PROOF.mkdir(parents=True, exist_ok=True)
    ck.contact_sheet(out, PROOF / "sapper_r55_3x.png", PROOF / "sapper_r55_sil_3x.png", scale=3, holds=holds)
    for nm, frs in out.items():
        print(f"{nm:14s} {len(frs)} drawings, ticks {sum(holds[nm])}, longest hold {max(holds[nm])}")
    if write:
        OUT.mkdir(parents=True, exist_ok=True)
        anchor = (ANCHOR_X, GROUND)
        bclips, bcell, banchor = trim_sheet({k: out[k] for k, _f, _h in BASE_CLIPS}, anchor)
        base = ck.write_extra_sheet(OUT / "sapper_r55.png", bclips, bcell, banchor, {"idle": {"holds": IDLE_H, "fps": 15, "loop": True, "raw": True},
                                                                                    "walk": {"holds": WALK_H, "fps": 15, "loop": True, "raw": True}})
        xclips, xcell, xanchor = trim_sheet({k: out[k] for k, _f, _h in ATTACK_CLIPS}, anchor)
        extra = ck.write_extra_sheet(OUT / "sapper_atk_r55.png", xclips, xcell, xanchor,
                                     {k: {"holds": h, "fps": 10, "loop": False, "raw": True} for k, _f, h in ATTACK_CLIPS})
        js = {"cell": base["cell"], "anchor": base["anchor"], "clips": base["clips"], "extra": [extra],
              "_about": "Run 55 lane N: tools/r55n/sapper55.py (the Wire Sapper on a rig of rigid parts: PixelLab N08 c0 body on the trooper / grenadier colours, N13 plate, N12 key drawings)"}
        (OUT / "sapper_r55.json").write_text(json.dumps(js, indent=1) + "\n", encoding="utf-8", newline="\n")
        print("wrote", OUT)


if __name__ == "__main__":
    main()
