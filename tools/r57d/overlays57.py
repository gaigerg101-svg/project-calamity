"""Run 57 lane D: the OVERLAY sheets of the Iron Procession (the parts the rig player places on each drawing's anchors, pre-rotated offline by
RotSprite; alpha 0/255; the drawing's own colours, glow states by a hot ramp on the part's own shading):
  * turret.png       rows = barrel glow off / red / gold, cols = 32 aim angles (col k = k * 11.25 deg clockwise from right); pivot = the ring
  * turret_base.png  rows = hull tilt steps, col 0 = empty (the base is baked into the hull), col 1 = turret_broken (batch 09a seed 91)
  * pod.png          rows = hull tilt steps, cols 0..3 = tilts 0/10/20/30 deg up-back about the rear-bottom hinge, col 4 = pod_broken (09b seed 94)
  * plate.png        rows = tilt steps, cols = off (empty) / red / gold: the wedge's own pixels on the danger / parry ramps
  * vents.png        rows = tilt steps, cols = off (empty) / red / amber
  * blade.png        rows = tilt steps, cols = off / red / gold: the lower dozer blade (batch 10 seed 101), pivot = its top (the slot under the wedge)
Writes assets/bosses/wasteland/r57/*.png and merges the overlay sections into data/bosses/r57_boss_rig.json (rig57.py --export keeps them).
python tools/r57d/overlays57.py"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import parts57 as P  # noqa: E402

B = ROOT / "tools/r57d/src"  # the kept candidates (copied out of proofs/: a merge drops sparse proofs from disk)
P57 = ROOT / "tools/r57d/src/parts57"
ASSETS = ROOT / "assets/bosses/wasteland/r57"
DATA = ROOT / "data/bosses/r57_boss_rig.json"
CO = P.CAN_O  # the origin inside the 256 x 192 context canvases
ROT_STEPS = P.ROT_STEPS
TURRET_SEED = "91"
POD_BROKEN_SEED = "99"  # batch 09c (the redo: a torn rack with one bent tube; 09b seed 94 was a low box)
BLADE_SEED = "106"  # batch 10b (metal: a hard lit front edge, riveted seams; batch 10 seed 101 read as hanging cloth, the lead 00:50)
ANCH = {"ring": (34, -130), "pod_hinge": (-63, -119), "plate": (82, -86), "vents": (-10, -123), "blade_slot": (85, -69)}


def hot(a: np.ndarray, kind: str) -> np.ndarray:
    """crimson-magenta (danger) or gold (the parry beat only) laid over the part's own values (tint keeps rivets, edges, scrapes)."""
    return P.tint(a, 0.93, 0.82, 1.35, 0.08) if kind == "red" else P.tint(a, 0.125, 0.85, 1.45, 0.1)


def load(p: Path) -> np.ndarray:
    return np.array(Image.open(p).convert("RGBA"))


def bake_rows(src: np.ndarray, pivot_canvas: tuple[int, int], size: tuple[int, int], states: list[np.ndarray | None], extra_deg: list[float] | None = None) -> np.ndarray:
    """rows = ROT_STEPS, cols = states (or extra_deg rotations of src); each cell = the state rotated about the pivot by the row's tilt."""
    w, h = size
    at = (w / 2.0, h / 2.0)
    cols = len(states)
    sheet = np.zeros((h * len(ROT_STEPS), w * cols, 4), np.uint8)
    for r, tilt in enumerate(ROT_STEPS):
        for c, st in enumerate(states):
            if st is None:
                continue
            deg = tilt + (extra_deg[c] if extra_deg else 0.0)
            cell = P.rotsprite(st, (pivot_canvas[0] + 0.5, pivot_canvas[1] + 0.5), deg, size, (at[0] + 0.5, at[1] + 0.5))
            sheet[r * h:(r + 1) * h, c * w:(c + 1) * w] = cell
    return sheet


def to_canvas(origin_xy: tuple[int, int]) -> tuple[int, int]:
    return origin_xy[0] + CO[0], origin_xy[1] + CO[1]


def main() -> None:
    ASSETS.mkdir(parents=True, exist_ok=True)
    data = json.loads(DATA.read_text(encoding="utf-8")) if DATA.exists() else {}
    data.setdefault("sheets", {})
    data["rot_steps"] = ROT_STEPS
    rel = lambda n: f"res://assets/bosses/wasteland/r57/{n}"  # noqa: E731

    # ---- the turret head: 32 angles x 3 barrel states
    head = load(P57 / "head_canvas.png")
    ring_c = to_canvas(ANCH["ring"])
    barrel_box = (P.BARREL_BOX[0] + (P.RING[0] - P.RING_SEED[0]), P.BARREL_BOX[1] + (P.RING[1] - P.RING_SEED[1]),
                  P.BARREL_BOX[2] + (P.RING[0] - P.RING_SEED[0]), P.BARREL_BOX[3] + (P.RING[1] - P.RING_SEED[1]))
    bm = np.zeros(head.shape[:2], bool)
    bm[barrel_box[1] + CO[1]:barrel_box[3] + CO[1], barrel_box[0] + CO[0]:barrel_box[2] + CO[0]] = True
    bm &= head[..., 3] > 0
    states = [head]
    for kind in ("red", "gold"):
        h2 = head.copy()
        part = np.zeros_like(head)
        part[bm] = head[bm]
        part = hot(part, kind)
        h2[bm] = part[bm]
        states.append(h2)
    # row 3: the lamp DARK (the entrance: the machine stands unlit, then its lamp and its cab slit come on): the glass's pale pixels -> dark glass
    dark = head.copy()
    rgb = dark[..., :3].astype(np.int32)
    glass = (dark[..., 3] > 0) & (rgb.min(-1) > 150)
    dark[glass, :3] = np.where((rgb[glass].sum(-1) > 600)[:, None], np.array([70, 80, 96]), np.array([44, 50, 62])).astype(np.uint8)
    states.append(dark)
    TW = 96
    tsheet = np.zeros((TW * len(states), TW * 32, 4), np.uint8)
    for si, st in enumerate(states):
        for k in range(32):
            cell = P.rotsprite(st, (ring_c[0] + 0.5, ring_c[1] + 0.5), k * 360.0 / 32.0, (TW, TW), (TW / 2 + 0.5, TW / 2 + 0.5))
            tsheet[si * TW:(si + 1) * TW, k * TW:(k + 1) * TW] = cell
    Image.fromarray(tsheet).save(ASSETS / "turret.png")
    tip = (P.BARREL_BOX[2] - 1 - P.RING_SEED[0], -129 - P.RING_SEED[1])
    data["turret"] = {"cell": [TW, TW], "pivot": [TW // 2, TW // 2], "anchor": "ring", "angles": 32, "states": ["off", "red", "gold", "dark"],
                      "muzzle_r": round(math.hypot(*tip), 1), "muzzle_deg": round(math.degrees(math.atan2(tip[1], tip[0])), 1),
                      "ring": list(ANCH["ring"]), "aim_min_deg": -80, "aim_max_deg": 25}
    data["sheets"]["turret"] = rel("turret.png")

    # ---- the stump (turret_broken) on the ring, by tilt step; col 0 empty (the base is in the hull drawing)
    stump = load(B / "09a_turret_broken" / f"cand_{TURRET_SEED}.png")
    SW = 64
    ssheet = bake_rows(stump, ring_c, (SW, SW), [None, stump])
    Image.fromarray(ssheet).save(ASSETS / "turret_base.png")
    data["turret_base"] = {"cell": [SW, SW], "pivot": [SW // 2, SW // 2], "anchor": "ring", "cols": ["intact", "broken"]}
    data["sheets"]["turret_base"] = rel("turret_base.png")

    # ---- the pod: tilts 0/10/20/30 up-back (counter-clockwise = negative) + broken
    pod = load(P57 / "pod_canvas.png")
    podb = load(B / "09c_pod_broken" / f"cand_{POD_BROKEN_SEED}.png")
    hinge_c = to_canvas(ANCH["pod_hinge"])
    PW = 112
    psheet = bake_rows(pod, hinge_c, (PW, PW), [pod, pod, pod, pod, podb], extra_deg=[0.0, -10.0, -20.0, -30.0, 0.0])
    Image.fromarray(psheet).save(ASSETS / "pod.png")
    mouth = (-47 - ANCH["pod_hinge"][0], -151 - ANCH["pod_hinge"][1])
    mouths = []
    for d in (0.0, -10.0, -20.0, -30.0):
        th = math.radians(d)
        mouths.append([round(mouth[0] * math.cos(th) - mouth[1] * math.sin(th)), round(mouth[0] * math.sin(th) + mouth[1] * math.cos(th))])
    data["pod"] = {"cell": [PW, PW], "pivot": [PW // 2, PW // 2], "anchor": "pod_hinge", "cols": ["tilt0", "tilt10", "tilt20", "tilt30", "broken"],
                   "mouth_by_step": mouths}
    data["sheets"]["pod"] = rel("pod.png")

    # ---- the plate (the wedge) glow states: its own pixels from the hull layer, on the red / gold ramps
    hull = load(ROOT / "proofs/r57/d/rig/parts/hull.png")  # cell coords (origin 120, 172)
    H, W = hull.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    poly = [[x + 120, y + 172] for x, y in P.PLATE_POLY]
    import bake52  # noqa: E402
    pm = bake52.point_in_poly(xx + 0.5, yy + 0.5, poly) & (hull[..., 3] > 0)
    wedge = np.zeros_like(hull)
    wedge[pm] = hull[pm]
    plate_c = (ANCH["plate"][0] + 120, ANCH["plate"][1] + 172)
    QW = 64
    plsheet = bake_rows(wedge, plate_c, (QW, QW), [None, hot(wedge, "red"), hot(wedge, "gold")])
    Image.fromarray(plsheet).save(ASSETS / "plate.png")
    data["plate"] = {"cell": [QW, QW], "pivot": [QW // 2, QW // 2], "anchor": "plate", "cols": ["off", "red", "gold"]}
    data["sheets"]["plate"] = rel("plate.png")

    # ---- the vents' glow: the vent box's dark slats lit
    vents = load(P57 / "vents_canvas.png")
    vents_c = to_canvas(ANCH["vents"])

    def lit(ramp: list) -> np.ndarray:
        v = vents.copy()
        m = v[..., 3] > 0
        lum = v[..., :3].astype(np.int32).sum(-1)
        dark = m & (lum < 3 * 70) & (lum > 3 * 14)
        hot = np.zeros_like(v)
        hot[dark] = v[dark]
        hot = P.ramp_recolour(hot, ramp, keep_dark=0)
        out = np.zeros_like(v)
        out[dark] = hot[dark]
        return out
    VW = 48
    vsheet = bake_rows(vents, vents_c, (VW, VW), [None, lit(P.RED), lit(P.AMBER)])
    Image.fromarray(vsheet).save(ASSETS / "vents.png")
    data["vents"] = {"cell": [VW, VW], "pivot": [VW // 2, VW // 2], "anchor": "vents", "cols": ["off", "red", "amber"]}
    data["sheets"]["vents"] = rel("vents.png")

    # ---- the lower blade (slides down out of the slot under the wedge in 8 ticks: the player shows its lower `d` rows)
    blade = load(B / "10b_blade" / f"cand_{BLADE_SEED}.png")
    ys, xs = np.nonzero(blade[..., 3] > 0)
    top_c = (ANCH["blade_slot"][0] + CO[0], int(ys.min()))
    BW, BH = 48, 96
    bstates = [blade, hot(blade, "red"), hot(blade, "gold")]
    bsheet = np.zeros((BH * len(ROT_STEPS), BW * 3, 4), np.uint8)
    for r, tilt in enumerate(ROT_STEPS):
        for c, st in enumerate(bstates):
            cell = P.rotsprite(st, (top_c[0] + 0.5, top_c[1] + 0.5), tilt, (BW, BH), (BW / 2 + 0.5, 4.5))
            bsheet[r * BH:(r + 1) * BH, c * BW:(c + 1) * BW] = cell
    Image.fromarray(bsheet).save(ASSETS / "blade.png")
    data["blade"] = {"cell": [BW, BH], "pivot": [BW // 2, 4], "anchor": "blade_slot", "cols": ["off", "red", "gold"], "length": int(ys.max() - ys.min() + 1),
                     "slide_ticks": 8}
    data["sheets"]["blade"] = rel("blade.png")
    # the cab slit OFF (the entrance's dark machine): the slit's amber pixels of the hull layer, dark, on the plate's anchor by tilt step
    amber = (hull[..., 3] > 0) & (hull[..., 0].astype(np.int32) > 150) & (hull[..., 0].astype(np.int32) > hull[..., 2].astype(np.int32) + 60)
    amber[:, : 120 + 30] = False
    eye = np.zeros_like(hull)
    eye[amber] = np.array([40, 30, 34, 255], np.uint8)
    esheet = bake_rows(eye, plate_c, (QW, QW), [eye])
    Image.fromarray(esheet).save(ASSETS / "eye.png")
    data["eye"] = {"cell": [QW, QW], "pivot": [QW // 2, QW // 2], "anchor": "plate", "cols": ["off"], "px": int(amber.sum())}
    data["sheets"]["eye"] = rel("eye.png")
    data["muzzles"] = {"vents": [ANCH["vents"][0], ANCH["vents"][1] - 5], "vents_a": [-16, -128], "vents_b": [-4, -128]}
    DATA.parent.mkdir(parents=True, exist_ok=True)
    DATA.write_text(json.dumps(data, indent=1), encoding="utf-8", newline="\n")
    print("overlays written:", sorted(p.name for p in ASSETS.glob("*.png")))


if __name__ == "__main__":
    main()
