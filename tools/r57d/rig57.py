"""Run 57 lane D: the Iron Procession on the rig (the pinned method: PixelLab-drawn RIGID parts, cut once, posed by curves, baked offline by
tools/r55a/bake55.py: RotSprite 8x, the drawing's own colours (keep_source_colours, the enemy rigs' precedent; the lead's 00:00 pick), joint outline
close, owner maps for the still-part check). The bake-off's first version is tools/r57d/rig57_bakeoff.py.

Coordinates: one CELL per drawing, 240 x 176, the boss's origin (the floor under the hull's centre, W's size block) at cell (120, 172); drawn facing
RIGHT (flip_h in game; the cell is symmetric about the origin's column). Parts:
  * hull  = batch 05 seed 32 cleaned by batch 06 seed 51 (legs painted out, rear closed) + the FIXED roof parts of batch 07 seed 71 (ring base,
    stack, vent box: tools/r57d/parts57.py); the bare hull (P3) = batch 08 seed 83 + the same wedge;
  * leg   = batch 02 seed 42 in three rigid segments (thigh + knee disc, shin, foot pad), x2 near (front group) and x2 far (one value step darker,
    10 px inward; the BACK group: drawn behind the hero);
  * the hull TILTS in some poses (kneel, coil, air, ram): every overlay (turret head, pod, stumps, plate glow, vents glow, lower blade) is placed by
    the rig player on the drawing's anchors (exported per drawing), pre-rotated by tools/r57d/overlays57.py for the tilt steps.
Poses (W's BOSS_DESIGN.md 2c71f92d1 section 9; sub-poses named so the boss can ask each part by its own clock):
  stand 4 loop, walk 8 by px (stride 40), brace 4 + tremble 2 loop, stomp 4/3/4, ram 6 by px (stride 56, blade down), ram_skid 3, ram_recover 4,
  aim 4 loop, kneel 4 + hold 2 loop, kneel_rise 4, air 3 + tuck 2 loop, coil 4 + tremble 2 loop, squat 4 + slam 2 + hold 2 loop, squat_rise 4.
python tools/r57d/rig57.py [--out=proofs/r57/d/rig] [--export]   (--export writes assets/bosses/wasteland/r57/body_*.png + data/bosses/r57_boss_rig.json)"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "r55a"))
sys.path.insert(0, str(ROOT / "tools" / "r52e"))
sys.path.insert(0, str(HERE))
import bake55  # noqa: E402

CW, CH = 240, 176
OX, OY = 120, 172
B = ROOT / "tools/r57d/src"  # the kept candidates (copied out of proofs/: a merge drops sparse proofs from disk)
P57 = ROOT / "tools/r57d/src/parts57"
ASSETS = ROOT / "assets/bosses/wasteland/r57"
DATA = ROOT / "data/bosses/r57_boss_rig.json"
FULL = ROOT / "tools/r57d/src/sheets"

M_CX, M_FLOOR = 96, 184  # the machine drawing (batch 05/06, flipped to face right): the hull's centre x, the floor y
CAN_DX, CAN_DY = -8, -16  # context canvas (origin (128, 188)) -> cell (origin (120, 172))
LEG = {"hip": (175.5, 106.5), "knee": (186.0, 134.0), "ankle": (178.0, 172.0), "sole_y": 185, "knee_r": 8.5, "foot_top": 176}
HULL_LIFT = 6  # the drawn leg is 7 px longer than seed 32's own: the hull rides 6 px higher (belly -64 at stand)
HIP_NEAR_F = (133 + (OX - M_CX), 113 + (OY - M_FLOOR) - HULL_LIFT)
HIP_NEAR_R = (42 + (OX - M_CX), 113 + (OY - M_FLOOR) - HULL_LIFT)
FAR_IN = 10
HULL_PIVOT = (OX, OY - 88)
# W 00:50: ALL FOUR legs are the BACK group (z -1, behind the hero who stands at a leg under the belly); the hull and its parts are the FRONT.
# The near legs are baked UNDER the hull (z 0.5 < hull 1): its hip housings show, and the Front layer keeps every hull pixel.
BACK = tuple(f"{seg}_{lid}" for lid in ("fn", "rn", "ff", "rf") for seg in ("thigh", "shin", "foot"))
# overlay anchors at rest (origin coords; the rig player puts each overlay's pivot here): tools/r57d/parts57.py, overlays57.py
ANCHORS = {"ring": (34, -130), "pod_hinge": (-63, -119), "plate": (82, -86), "vents": (-10, -123), "blade_slot": (85, -69), "lamp": (43, -143)}


def snap_to(a: np.ndarray, pal: np.ndarray) -> np.ndarray:
    out = a.copy()
    m = out[..., 3] > 0
    if not m.any():
        return out
    rgb = out[m][:, :3].astype(np.int32)
    d = ((rgb[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    out[m, :3] = pal[d.argmin(1)].astype(np.uint8)
    out[..., 3] = np.where(m, 255, 0)
    return out


def darker(a: np.ndarray, pal: np.ndarray, k: float = 0.72) -> np.ndarray:
    out = a.copy()
    m = out[..., 3] > 0
    out[m, :3] = np.clip(out[m, :3].astype(np.float32) * k, 0, 255).astype(np.uint8)
    return snap_to(out, pal)


def place(src: np.ndarray, dx: int, dy: int, size: tuple[int, int] = (CW, CH)) -> np.ndarray:
    cell = np.zeros((size[1], size[0], 4), np.uint8)
    ys, xs = np.nonzero(src[..., 3] > 0)
    ty, tx = ys + dy, xs + dx
    ok = (ty >= 0) & (ty < size[1]) & (tx >= 0) & (tx < size[0])
    cell[ty[ok], tx[ok]] = src[ys[ok], xs[ok]]
    return cell


def over(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    out = a.copy()
    m = b[..., 3] > 0
    out[m] = b[m]
    return out


def load_hull() -> np.ndarray:
    im = np.array(Image.open(B / "06_hull_clean" / "cand_51.png").convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT))
    im[127:] = 0
    im[:, 200:] = 0
    hull = place(im, OX - M_CX, OY - M_FLOOR - HULL_LIFT)
    fixed = np.array(Image.open(P57 / "fixed_canvas.png").convert("RGBA"))
    hull = over(hull, place(fixed, CAN_DX, CAN_DY))
    # the belly's underside where he stands most of the fight (the lead 01:07; batch X6 seed 602: a hydraulic line, hanging cables, a drip),
    # drawn in context on the stand drawing (hull at rest): part of the hull layer, rigid
    belly = np.array(Image.open(B / "X6_belly" / "cand_602.png").convert("RGBA"))
    belly[..., 3] = np.where(belly[..., 3] > 0, 255, 0)
    return over(hull, place(belly, CAN_DX, CAN_DY))


def load_bare(hull: np.ndarray, damaged: bool = True) -> np.ndarray:
    ch = np.array(Image.open(B / "08_hull_bare" / "cand_83.png").convert("RGBA"))
    bare = place(ch, CAN_DX, CAN_DY)
    wedge = hull.copy()
    wedge[:, : OX + 66] = 0  # only the wedge (x >= 66) of the armoured hull
    wedge[: OY - 112] = 0
    bare = over(bare, wedge)
    if not damaged:
        return bare
    # phase 3's damage (the lead 03:59; batch X10 seed 1003, drawn in context on the bare stand drawing): scorch and ONE glowing crack from the
    # porthole, a step below the plea's cracked hull (X1); the bare hull shows only in phase 3, so this is phase 3's look
    worn = np.array(Image.open(B / "X10_bare_worn" / "cand_1003.png").convert("RGBA"))
    return over(bare, place(worn, CAN_DX, CAN_DY))


def load_worn(hull: np.ndarray) -> np.ndarray:
    """the ARMOUR WORN for phase 2 (the lead 03:13; batch X7 seed 701, drawn in context on the stand drawing: scorch, pocks, the front plate torn
    open): its pixels inside the hull-plates mask laid over the clean hull, a rigid hull variant baked into every pose like the clean one."""
    worn = np.array(Image.open(B / "X7_worn" / "cand_701.png").convert("RGBA"))
    return over(hull, place(worn, CAN_DX, CAN_DY))


def load_cracked() -> np.ndarray:
    """the bare hull CRACKING (batch X1 seed 403, drawn in context on the bare kneel's hold drawing: rot 8 about the rear hips) brought back to the
    rest pose by the inverse rotation (RotSprite), so the rig poses it like any hull: a rigid hull variant, never a redraw per frame."""
    import parts57  # noqa: E402
    x1 = np.array(Image.open(B / "X1_crack" / "cand_403.png").convert("RGBA"))
    cell = place(x1, CAN_DX, CAN_DY)
    q = (OX - 54 + 0.5, OY - 77 + 0.5)
    back = parts57.rotsprite(cell, q, -8.0, (CW, CH), q)
    return back


def cut_leg(seed: str = "42") -> dict[str, np.ndarray]:
    im = np.array(Image.open(B / "02_leg" / f"cand_{seed}.png").convert("RGBA"))
    im[:, :150] = 0
    H, W = im.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    kx, ky = LEG["knee"]
    disc = (xx - kx) ** 2 + (yy - ky) ** 2 <= LEG["knee_r"] ** 2
    alpha = im[..., 3] > 0
    thigh = alpha & ((yy < ky - 4) | disc)
    foot = alpha & (yy >= LEG["foot_top"]) & ~thigh
    shin = alpha & ~thigh & ~foot
    out = {}
    for name, m in (("thigh", thigh), ("shin", shin), ("foot", foot)):
        a = np.zeros_like(im)
        a[m] = im[m]
        out[name] = a
    return out


def ik(hip: tuple[float, float], foot: tuple[float, float], l1: float, l2: float, knee_fwd: bool = True) -> tuple[float, float]:
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    d = max(1e-3, min(l1 + l2 - 1e-3, math.hypot(dx, dy)))
    base = math.atan2(dy, dx)
    c = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
    off = math.acos(max(-1.0, min(1.0, c)))
    a1 = base - off if knee_fwd else base + off
    kx, ky = hip[0] + l1 * math.cos(a1), hip[1] + l1 * math.sin(a1)
    a2 = math.atan2(foot[1] - ky, foot[0] - kx)
    return a1, a2


def ease(t: float) -> float:
    return 0.5 - 0.5 * math.cos(math.pi * max(0.0, min(1.0, t)))


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


class Machine:
    def __init__(self, out: Path, bare: bool = False, cracked: bool = False, worn: bool = False):
        self.out = out
        (out / "parts").mkdir(parents=True, exist_ok=True)
        hull = load_hull()
        pal_hull = load_bare(hull, damaged=False) if bare else hull  # the far legs' darker palette from the UNDAMAGED hull (X7 / X10 change no leg)
        if worn:
            hull = load_worn(hull)
        if bare:
            hull = load_bare(hull)
        if cracked:
            hull = load_cracked()
            pal_hull = hull
        self.hull_cell = hull
        leg = cut_leg()
        cols = [pal_hull[pal_hull[..., 3] > 0][:, :3]] + [v[v[..., 3] > 0][:, :3] for v in leg.values()]
        self.pal = np.unique(np.concatenate(cols).astype(np.int32), axis=0)
        hx, hy = LEG["hip"]
        kx, ky = LEG["knee"]
        ax, ay = LEG["ankle"]
        self.l1 = math.hypot(kx - hx, ky - hy)
        self.l2 = math.hypot(ax - kx, ay - ky)
        self.rest1 = math.atan2(ky - hy, kx - hx)
        self.rest2 = math.atan2(ay - ky, ax - kx)
        self.sole_drop = LEG["sole_y"] - ay
        self.rest_fx = ax - hx
        tag = "_cracked" if cracked else ("_bare" if bare else ("_worn" if worn else ""))
        self.parts: list[dict] = []
        hp = out / "parts" / f"hull{tag}.png"
        Image.fromarray(hull).save(hp)
        self.parts.append({"name": "hull", "layer": str(hp.relative_to(ROOT)).replace("\\", "/"), "pivot": list(HULL_PIVOT), "parent": None, "z": 1})
        self.legs: dict[str, dict] = {}
        for lid, hip, near in (("fn", HIP_NEAR_F, True), ("rn", HIP_NEAR_R, True),
                               ("ff", (HIP_NEAR_F[0] - FAR_IN, HIP_NEAR_F[1]), False), ("rf", (HIP_NEAR_R[0] + FAR_IN, HIP_NEAR_R[1]), False)):
            dx, dy = int(round(hip[0] - hx)), int(round(hip[1] - hy))
            piv = {"thigh": (hx + dx, hy + dy), "shin": (kx + dx, ky + dy), "foot": (ax + dx, ay + dy)}
            for seg in ("thigh", "shin", "foot"):
                lay = place(leg[seg], dx, dy)
                if not near:
                    lay = darker(lay, self.pal)
                p = out / "parts" / f"{seg}_{lid}.png"
                Image.fromarray(lay).save(p)
                par = None if seg == "thigh" else (f"thigh_{lid}" if seg == "shin" else f"shin_{lid}")
                z = (0.5 if near else 0.0) + {"thigh": 0.2, "shin": 0.1, "foot": 0.0}[seg]
                self.parts.append({"name": f"{seg}_{lid}", "layer": str(p.relative_to(ROOT)).replace("\\", "/"), "pivot": [piv[seg][0], piv[seg][1]], "parent": par, "z": z})
            self.legs[lid] = {"hip": (float(hip[0]), float(hip[1])), "near": near}
        sp = out / "parts" / "_src.png"
        Image.fromarray(np.zeros((CH, CW, 4), np.uint8)).save(sp)
        self.src = str(sp.relative_to(ROOT)).replace("\\", "/")
        self.names = [p["name"] for p in self.parts]

    @staticmethod
    def hull_xf(rot: float, about: tuple[float, float], dx: float, dy: float):
        """the hull's transform: rotate `rot` deg (+ = clockwise = the FRONT down) about `about` (origin coords), then move (dx, dy).
        bake55 rotates a part about its own pivot P then translates d: to rotate about Q instead, d = R(P - Q) + Q - P + (dx, dy)."""
        th = math.radians(rot)
        c, s = math.cos(th), math.sin(th)
        qx, qy = OX + about[0], OY + about[1]
        px, py = HULL_PIVOT
        rx, ry = (px - qx) * c - (py - qy) * s, (px - qx) * s + (py - qy) * c
        d = (rx + qx - px + dx, ry + qy - py + dy)

        def T(x: float, y: float) -> tuple[float, float]:
            return px + (x - px) * c - (y - py) * s + d[0], py + (x - px) * s + (y - py) * c + d[1]
        return d, T

    def frame(self, feet: dict[str, tuple[float, float]], rot: float = 0.0, about: tuple[float, float] = (0.0, -88.0), dx: float = 0.0,
              dy: float = 0.0, knee: dict[str, bool] | None = None) -> dict:
        """feet: leg id -> (the ankle's x offset from the hip's REST x, lift px)."""
        d, T = self.hull_xf(rot, about, dx, dy)
        fr: dict = {"hull": {"rot": rot, "dx": d[0], "dy": d[1]}, "_T": T, "_rot": rot}
        for lid, L in self.legs.items():
            hx0, hy0 = L["hip"]
            hx, hy = T(hx0, hy0)
            fx, lift = feet[lid]
            ankle = (hx0 + fx, OY - self.sole_drop - lift)
            a1, a2 = ik((hx, hy), ankle, self.l1, self.l2, (knee or {}).get(lid, True))
            r1 = math.degrees(a1 - self.rest1)
            r2 = math.degrees(a2 - self.rest2) - r1
            r3 = -(r1 + r2)
            fr[f"thigh_{lid}"] = {"rot": r1, "dx": hx - hx0, "dy": hy - hy0}
            fr[f"shin_{lid}"] = {"rot": r2, "dx": 0.0, "dy": 0.0}
            fr[f"foot_{lid}"] = {"rot": r3, "dx": 0.0, "dy": 0.0}
        return fr

    def bake(self, name: str, frames: list[dict]) -> list[tuple[Image.Image, np.ndarray, dict]]:
        clean = [{k: v for k, v in f.items() if not k.startswith("_")} for f in frames]
        rig = {"source": self.src, "keep_source_colours": True, "parts": self.parts, "frames": clean}
        return bake55.bake(rig, self.out / name)


# ------------------------------------------------------------------ the poses (feet x offsets are from each hip's REST x)

PHASE = {"rn": 0.0, "fn": 0.25, "rf": 0.5, "ff": 0.75}


def stand(m: Machine) -> list[dict]:
    f0 = m.rest_fx
    return [m.frame({k: (f0, 0.0) for k in m.legs}, dy=b) for b in (0, 0, 1, 1)]


def walk(m: Machine, n: int = 8, stride: float = 40.0, swing: float = 0.25, lift: float = 8.0) -> list[dict]:
    f0 = m.rest_fx
    out = []
    for i in range(n):
        t = i / n
        feet = {}
        for lid in m.legs:
            p = (t + PHASE[lid]) % 1.0
            if p < swing:
                s = ease(p / swing)
                feet[lid] = (f0 - stride / 2 + stride * s, lift * math.sin(math.pi * p / swing))
            else:
                s = (p - swing) / (1 - swing)
                feet[lid] = (f0 + stride / 2 - stride * s, 0.0)
        out.append(m.frame(feet, dy=1.0 if i % 2 == 1 else 0.0))
    return out


def splay(m: Machine, amt: float) -> dict[str, tuple[float, float]]:
    f0 = m.rest_fx
    return {"fn": (f0 + amt, 0.0), "ff": (f0 + amt, 0.0), "rn": (f0 - amt, 0.0), "rf": (f0 - amt, 0.0)}


def brace(m: Machine) -> list[dict]:
    out = []
    for i in range(4):
        t = ease((i + 1) / 4)
        out.append(m.frame(splay(m, 6 * t), dy=6 * t, rot=-1.0 * t, about=(-40, -90)))
    out.append(m.frame(splay(m, 6), dy=6, rot=-1.0, about=(-40, -90)))
    out.append(m.frame(splay(m, 6), dy=7, rot=-1.0, about=(-40, -90), dx=1))
    return out


def stomp(m: Machine) -> list[dict]:
    f0 = m.rest_fx
    out = []
    for i, L in enumerate((8, 18, 28, 32)):
        t = (i + 1) / 4
        feet = splay(m, 3 * t)
        feet["fn"] = (f0 + 10 * t, L)
        out.append(m.frame(feet, rot=-3.0 * t, about=(-54, -77)))
    for L, r, dy in ((14, -1.0, 1), (0, 1.5, 3), (0, 1.0, 2)):
        feet = splay(m, 3)
        feet["fn"] = (f0 + 12, L)
        out.append(m.frame(feet, rot=r, about=(-54, -77), dy=dy))
    for i in range(4):
        t = ease((i + 1) / 4)
        feet = splay(m, 3 * (1 - t))
        feet["fn"] = (lerp(f0 + 12, f0, t), 0.0)
        out.append(m.frame(feet, rot=lerp(1.0, 0.0, t), about=(-54, -77), dy=lerp(2, 0, t)))
    return out


def ram_run(m: Machine, n: int = 6, stride: float = 56.0) -> list[dict]:
    f0 = m.rest_fx
    out = []
    for i in range(n):
        t = i / n
        feet = {}
        for lid, ph in (("fn", 0.0), ("ff", 0.06), ("rn", 0.5), ("rf", 0.56)):
            p = (t + ph) % 1.0
            if p < 0.4:
                s = ease(p / 0.4)
                feet[lid] = (f0 - stride / 2 + stride * s, 12 * math.sin(math.pi * p / 0.4))
            else:
                s = (p - 0.4) / 0.6
                feet[lid] = (f0 + stride / 2 - stride * s, 0.0)
        out.append(m.frame(feet, rot=3.0, dy=8 + (2 if i % 3 == 1 else 0)))
    return out


def ram_skid(m: Machine) -> list[dict]:
    f0 = m.rest_fx
    out = []
    for i, (fr, rr, dy) in enumerate(((22, 4.0, 9), (26, 6.0, 10), (24, 4.0, 9))):
        feet = {"fn": (f0 + fr, 0.0), "ff": (f0 + fr - 2, 0.0), "rn": (f0 + 6, 0.0), "rf": (f0 + 4, 0.0)}
        out.append(m.frame(feet, rot=rr, about=(60, -70), dy=dy, dx=2 * (i + 1)))
    return out


def ram_recover(m: Machine) -> list[dict]:
    f0 = m.rest_fx
    out = []
    for i in range(4):
        t = ease((i + 1) / 4)
        feet = {"fn": (lerp(f0 + 24, f0, t), 0.0), "ff": (lerp(f0 + 22, f0, t), 0.0), "rn": (lerp(f0 + 6, f0, t), 0.0), "rf": (lerp(f0 + 4, f0, t), 0.0)}
        out.append(m.frame(feet, rot=lerp(4.0, 0.0, t), about=(60, -70), dy=lerp(9, 0, t), dx=lerp(6, 0, t)))
    return out


def aim(m: Machine) -> list[dict]:
    f0 = m.rest_fx
    return [m.frame({k: (f0, 0.0) for k in m.legs}, dy=b) for b in (1, 1, 2, 2)]


# R58B begin: Run 58 lane B (the critic's 4th worst: "the machine never changes pose for an attack"): the turret's WIND-UP drawn on the body. It braces for
# the recoil: the front legs plant forward, the rear sits, the hull rocks NOSE-UP 5 deg about the turret ring (the ring, so the muzzle and the beam stay
# where they were), then trembles while the beam's line holds (wind 4 x 5, tremble 2 x 6, looped).
def aim_brace(m: Machine) -> list[dict]:
    f0 = m.rest_fx
    out = []
    for i in range(4):
        t = ease((i + 1) / 4)
        feet = {"fn": (f0 + 8 * t, 0.0), "ff": (f0 + 8 * t, 0.0), "rn": (f0 - 5 * t, 0.0), "rf": (f0 - 5 * t, 0.0)}
        out.append(m.frame(feet, rot=-5.0 * t, about=(34, -130), dy=1 + t))  # dy 1..2 as the old aim's bob: the ring (the muzzle's pivot) where it was
    feet = {"fn": (f0 + 8, 0.0), "ff": (f0 + 8, 0.0), "rn": (f0 - 5, 0.0), "rf": (f0 - 5, 0.0)}
    out.append(m.frame(feet, rot=-5.0, about=(34, -130), dy=2))
    out.append(m.frame(feet, rot=-5.6, about=(34, -130), dy=2))
    return out
# R58B end


def kneel(m: Machine) -> list[dict]:
    out = []
    for i in range(4):
        t = ease((i + 1) / 4)
        out.append(m.frame(splay(m, 4 * t), rot=8.0 * t, about=(-54, -77)))
    out.append(m.frame(splay(m, 4), rot=8.0, about=(-54, -77)))
    out.append(m.frame(splay(m, 4), rot=8.0, about=(-54, -77), dy=1))
    return out


def kneel_rise(m: Machine) -> list[dict]:
    return [m.frame(splay(m, 4 * (1 - ease((i + 1) / 4))), rot=8.0 * (1 - ease((i + 1) / 4)), about=(-54, -77)) for i in range(4)]


def air(m: Machine) -> list[dict]:
    f0 = m.rest_fx
    out = []
    for i in range(3):
        t = (i + 1) / 3
        out.append(m.frame({k: (f0 - 6 * t, 0.0) for k in m.legs}, rot=-5.0 * t, dy=-6 * t))
    for j in range(2):
        out.append(m.frame({k: (f0 + (4 if k[0] == "f" else -4), 30.0 + j) for k in m.legs}, rot=-2.0 + j, dy=-6))
    return out


def coil(m: Machine) -> list[dict]:
    """the leap's own crouch, unmistakable beside brace / kneel (the lead 00:31): the REAR sits ~20 px down with its legs folded hard (feet drawn
    forward under the belly), the nose tips UP 8 deg, the front legs stretched forward; the hold trembles 2 px."""
    f0 = m.rest_fx
    out = []
    for i in range(4):
        t = ease((i + 1) / 4)
        feet = {"fn": (f0 + 14 * t, 0.0), "ff": (f0 + 14 * t, 0.0), "rn": (f0 + 18 * t, 0.0), "rf": (f0 + 18 * t, 0.0)}
        out.append(m.frame(feet, rot=-8.0 * t, about=(37, -77), dx=-4 * t, dy=4 * t))
    for j in range(2):  # the belly over the hero stays >= 52 px (W's rule): the middle drops 9-11 px, the rear sits ~20
        feet = {"fn": (f0 + 14, 0.0), "ff": (f0 + 14, 0.0), "rn": (f0 + 18, 0.0), "rf": (f0 + 18, 0.0)}
        out.append(m.frame(feet, rot=-8.0, about=(37, -77), dx=-4 - 2 * j, dy=4 + 2 * j))
    return out


def fwd(m: Machine, amt: float) -> dict[str, tuple[float, float]]:
    """every foot `amt` px FORWARD of its rest (+x): the knees all stay forward-up (the 2-bone chain never flips: no pop)."""
    return {k: (m.rest_fx + amt, 0.0) for k in m.legs}


def squat(m: Machine) -> list[dict]:
    """the belly drop: the legs bend and the hull sinks 16 (wind-up 4), then SLAMS to the floor (belly at -4: 2 drawings) as every foot slides
    forward (the knees fold forward-up, below the roof line: in game a folded knee over the roof read as a black ladder, 00:53), holds (2)."""
    out = []
    for i in range(4):
        t = ease((i + 1) / 4)
        out.append(m.frame(fwd(m, 6 * t), dy=16 * t))
    for dy, f in ((40, 26), (60, 44)):
        out.append(m.frame(fwd(m, f), dy=dy))
    out.append(m.frame(fwd(m, 44), dy=60))
    out.append(m.frame(fwd(m, 44), dy=59))
    return out


def squat_rise(m: Machine) -> list[dict]:
    return [m.frame(fwd(m, lerp(44, 0, ease((i + 1) / 4))), dy=lerp(60, 0, ease((i + 1) / 4))) for i in range(4)]


def shed(m: Machine) -> list[dict]:
    """P3's line (one-off, 6 x 10 ticks): the armour blows off: it braces and shudders (2), JOLTS up at the blast (the turret, the pod and
    the plates fly: the rig player's overlays), comes down splayed (2) and settles low in the bare stance."""
    out = [m.frame(splay(m, 6), dy=6, dx=1), m.frame(splay(m, 6), dy=8, dx=-1),
           m.frame(splay(m, 8), dy=-8, rot=-3.0), m.frame(splay(m, 10), dy=-3, rot=-1.0),
           m.frame(splay(m, 10), dy=4, rot=1.0), m.frame(splay(m, 6), dy=2)]
    return out


def hop(m: Machine) -> list[dict]:
    """W 02:25: the BACK-HOP (the ram's and the bolt's back-off, ~6 px/tick away from him, the blade raised): a bounding hop toward its rear,
    one hop per 72 px (by px, |t|: never played reversed): crouch, push (the feet thrown forward as the body goes back), up (the body 12 px
    off the floor, the legs gathered), the landing reach, the absorb."""
    f0 = m.rest_fx
    k = [  # (feet x offset, feet lift, hull dy, hull rot)
        (0.0, 0.0, 6.0, 2.0),
        (12.0, 0.0, -2.0, -2.0),
        (4.0, 10.0, -12.0, -3.0),
        (-6.0, 12.0, -13.0, -1.0),
        (-12.0, 2.0, -3.0, 1.0),
        (-4.0, 0.0, 5.0, 2.0),
    ]
    return [m.frame({lid: (f0 + fx, lift) for lid in m.legs}, dy=dy, rot=rot) for fx, lift, dy, rot in k]


def plea(m: Machine) -> list[dict]:
    """the plea at 1 HP (and the death's first poses): a pose nobody mistakes (the lead 01:35): the front legs fold under it and the nose goes
    down to the floor (the hull tips 22 deg about the rear hips), the rear legs stay up; the hold trembles 1 px. Not the punish kneel."""
    f0 = m.rest_fx
    out = []
    for i in range(4):
        t = ease((i + 1) / 4)
        feet = {"fn": (f0 + 30 * t, 0.0), "ff": (f0 + 30 * t, 0.0), "rn": (f0 - 4 * t, 0.0), "rf": (f0 - 4 * t, 0.0)}
        out.append(m.frame(feet, rot=22.0 * t, about=(-54, -77)))
    for j in range(2):
        feet = {"fn": (f0 + 30, 0.0), "ff": (f0 + 30, 0.0), "rn": (f0 - 4, 0.0), "rf": (f0 - 4, 0.0)}
        out.append(m.frame(feet, rot=22.0, about=(-54, -77), dy=j))
    return out


def wreck(m: Machine) -> list[dict]:
    """the death's collapse (one-off), continuing the plea (nose down 22 deg, the front legs folded): the rear legs give and the hull settles
    flat on the floor (3 drawings), then lies there (the last, held: tools/r57d/death57.py lays the burnt wreck, batch X2, over it)."""
    f0 = m.rest_fx
    out = []
    for i in range(3):
        t = ease((i + 1) / 4)
        feet = {"fn": (f0 + lerp(30, 40, t), 0.0), "ff": (f0 + lerp(30, 40, t), 0.0), "rn": (f0 + lerp(-4, 40, t), 0.0), "rf": (f0 + lerp(-4, 40, t), 0.0)}
        out.append(m.frame(feet, dy=56 * t, rot=lerp(22.0, 4.0, t), about=(-54, -77)))
    out.append(m.frame(fwd(m, 40), dy=56, rot=4.0, about=(-54, -77)))
    return out


# R58B begin: Run 58 lane B (item 1b, the critic and ITER_D weak 2: "stiff at the top of the leap": four feet lifted 30 px together, held 8 + 8 on a loop):
# the LEAP played as an arc of 9 drawings over the move's 48 air ticks: the push-off (the rear legs drive back, the fore legs reach up and forward, the
# nose rises), the rise (the hind legs trail), the TUCK at the top (all four folded up under the hull, the far pair a beat behind the near), the
# reach down (the fore legs open toward the floor, the nose dips) and the landing reach. Far legs offset from the near ones (depth, never in step).
def leap_air(m: Machine) -> list[dict]:
    f0 = m.rest_fx
    k = [  # (fore fx, fore lift, hind fx, hind lift, hull rot, hull dy)
        (16.0, 18.0, -14.0, 4.0, -6.0, -6.0),
        (18.0, 22.0, -18.0, 10.0, -5.0, -7.0),
        (14.0, 28.0, -12.0, 20.0, -3.0, -7.0),
        (6.0, 34.0, -4.0, 30.0, -1.0, -6.0),
        (5.0, 35.0, -3.0, 32.0, 0.0, -7.0),
        (6.0, 34.0, -4.0, 31.0, 1.0, -6.0),
        (12.0, 22.0, -6.0, 26.0, 2.5, -5.0),
        (14.0, 10.0, -8.0, 18.0, 3.5, -4.0),
        (10.0, 3.0, -6.0, 8.0, 4.0, -3.0),
    ]
    out = []
    for i, (ffx, fl, hfx, hl, rot, dy) in enumerate(k):
        lag = k[max(0, i - 1)]  # the far pair a beat behind
        feet = {"fn": (f0 + ffx, fl), "rn": (f0 + hfx, hl), "ff": (f0 + lag[0] - 2.0, lag[1] - 1.0), "rf": (f0 + lag[2] + 2.0, lag[3] - 1.0)}
        out.append(m.frame(feet, rot=rot, dy=dy))
    return out
# R58B end


# R58B begin: Run 58 lane B (item 1a): the LEG SWEEP's own drawing. The near REAR foot cocks back and up (wind-up 4: the hull's nose dips 2 deg as the
# weight goes forward), scrapes FORWARD along the floor under the belly (strike 2, smeared), and is set down again (recover 4). The wave it kicks runs
# from the rear foot forward under the belly (game/bosses/wasteland/r57/r57_boss.gd _r58b_back_sweep).
def sweep(m: Machine) -> list[dict]:
    f0 = m.rest_fx
    out = []
    for i in range(4):
        t = ease((i + 1) / 4)
        feet = splay(m, 2 * t)
        feet["rn"] = (f0 - 22 * t, 16 * t)
        out.append(m.frame(feet, rot=2.0 * t, about=(37, -77), dy=2 * t))
    for fx, lift, r in ((10.0, 4.0, 1.0), (34.0, 1.0, -0.5)):
        feet = splay(m, 2)
        feet["rn"] = (f0 + fx, lift)
        out.append(m.frame(feet, rot=r, about=(37, -77), dy=1))
    for i in range(4):
        t = ease((i + 1) / 4)
        feet = splay(m, 2 * (1 - t))
        feet["rn"] = (lerp(f0 + 34, f0, t), 6 * math.sin(math.pi * t))
        out.append(m.frame(feet, rot=lerp(-0.5, 0.0, t), about=(37, -77), dy=lerp(1, 0, t)))
    return out
# R58B end


# name: (frames fn, holds, loop_from (-1 = one-off), by_px stride or 0, smear drawings, blade 0..1 or None)
POSES = {
    "stand": (stand, [10, 10, 10, 10], 0, 0, [], None),
    "walk": (lambda m: walk(m, n=12), [4] * 12, 0, 40, [], None),  # 12 drawings a 40 px stride: ~2.8 ticks a drawing at 1.2 px/tick (was 8: 4.2)
    "brace": (brace, [4, 4, 4, 4, 6, 6], 4, 0, [], None),
    "stomp": (stomp, [6, 6, 6, 6, 4, 4, 4, 6, 6, 6, 6], -1, 0, [4, 5], None),
    "ram": (ram_run, [4] * 6, 0, 56, [], 1.0),
    "ram_skid": (ram_skid, [4, 4, 4], -1, 0, [], 1.0),
    "ram_recover": (ram_recover, [4, 4, 4, 4], -1, 0, [], 0.0),
    "aim": (aim_brace, [5, 5, 5, 5, 6, 6], 4, 0, [], None),  # R58B: was (aim, [10, 10, 10, 10], 0, ...): a stand that bobbed 1 px
    "kneel": (kneel, [5, 5, 5, 5, 8, 8], 4, 0, [], None),
    "kneel_rise": (kneel_rise, [5, 5, 5, 5], -1, 0, [], None),
    "air": (leap_air, [4, 4, 4, 6, 6, 6, 6, 6, 6], -1, 0, [], None),  # R58B: was (air, [4, 4, 4, 8, 8], 3, ...): the 48 air ticks as one arc
    "coil": (coil, [5, 5, 5, 5, 6, 6], 4, 0, [], None),
    "squat": (squat, [5, 5, 5, 5, 3, 3, 8, 8], 6, 0, [4, 5], None),
    "squat_rise": (squat_rise, [5, 5, 5, 5], -1, 0, [], None),
    "shed": (shed, [10, 10, 10, 10, 10, 10], -1, 0, [], None),
    "plea": (plea, [6, 6, 6, 6, 10, 10], 4, 0, [], None),
    "hop": (hop, [2, 2, 2, 2, 2, 2], 0, 72, [], 0.0),
    "wreck": (wreck, [6, 6, 6, 12], -1, 0, [], None),
    "sweep": (sweep, [9, 9, 9, 9, 3, 3, 6, 6, 6, 6], -1, 0, [4, 5], None),  # R58B: the leg sweep (last row: every other row keeps its number)
}


def smear(prev: Image.Image, cur: Image.Image, own_prev: np.ndarray, moving: list[int]) -> Image.Image:
    """a motion smear: the moving parts' pixels of the previous drawing, darkened, checker-dithered (alpha stays 0/255), UNDER the new drawing."""
    a = np.array(prev.convert("RGBA"))
    c = np.array(cur.convert("RGBA"))
    H, W = a.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    m = np.isin(own_prev, moving) & (a[..., 3] > 0) & (c[..., 3] == 0) & (((xx + yy) % 2) == 0)
    out = c.copy()
    out[m, :3] = (a[m, :3].astype(np.float32) * 0.55).astype(np.uint8)
    out[m, 3] = 255
    return Image.fromarray(out)


def bake_all(m: Machine) -> dict:
    res = {}
    for pose, (fn, holds, loop_from, px, smears, blade) in POSES.items():
        frames = fn(m)
        assert len(frames) == len(holds), (pose, len(frames), len(holds))
        baked = m.bake(pose, frames)
        if smears:
            moving = [i for i, n in enumerate(m.names) if n != "hull"]
            for si in smears:
                im, own, key = baked[si]
                baked[si] = (smear(baked[si - 1][0], im, baked[si - 1][1], moving), own, key)
        res[pose] = (baked, frames, holds, {"loop_from": loop_from, "by_px": px, "blade": blade})
    return res


def anchors_of(fr: dict) -> dict:
    T = fr["_T"]
    out = {}
    for k, (x, y) in ANCHORS.items():
        wx, wy = T(OX + x, OY + y)
        out[k] = [int(round(wx - OX)), int(round(wy - OY))]
    out["rot"] = round(float(fr["_rot"]), 2)
    return out


def export(m: Machine, res: dict, res_bare: dict | None, res_worn: dict | None = None) -> None:
    ASSETS.mkdir(parents=True, exist_ok=True)
    ncol = max(len(v[0]) for v in res.values())
    far_ix = [i for i, n in enumerate(m.names) if n in BACK]
    data = {"_about": "Run 57 lane D: the Iron Procession's drawings (tools/r57d/rig57.py --export). One CELL per drawing; row = pose; the origin "
                      "(the floor under the hull's centre) at `origin` inside the cell; facing right (flip_h for left). body_front = the hull and what "
                      "is fixed to it (z_front, in front of the hero), body_back = all four legs (z_back, behind him: W 00:50). anchors per drawing: where each overlay's pivot "
                      "goes (origin coords) and the hull's tilt (deg, + = front down). by_px > 0: t is px walked (W), one cycle per by_px px.",
            "cell": [CW, CH], "origin": [OX, OY], "z_back": -1, "z_front": 1,
            "sheets": {"body_front": "res://assets/bosses/wasteland/r57/body_front.png", "body_back": "res://assets/bosses/wasteland/r57/body_back.png"},
            "poses": {}}
    for tag, R in (("", res), ("_bare", res_bare), ("_worn", res_worn)):
        if R is None:
            continue
        front = Image.new("RGBA", (CW * ncol, CH * len(R)), (0, 0, 0, 0))
        back = Image.new("RGBA", (CW * ncol, CH * len(R)), (0, 0, 0, 0))
        for row, (pose, (baked, frames, holds, meta)) in enumerate(R.items()):
            for col, (im, own, _k) in enumerate(baked):
                a = np.array(im.convert("RGBA"))
                isfar = np.isin(own, far_ix)
                fa = a.copy()
                fa[isfar] = 0
                fa[OY + 1:] = 0  # nothing of the hull below the floor line (the squat's slam crushes the hanging cables into it)
                ba = np.zeros_like(a)
                ba[isfar] = a[isfar]
                front.paste(Image.fromarray(fa), (col * CW, row * CH))
                back.paste(Image.fromarray(ba), (col * CW, row * CH))
            if tag == "":
                pd = {"row": row, "frames": len(baked), "holds": holds, "loop": meta["loop_from"] >= 0, "loop_from": meta["loop_from"],
                      "anchors": [anchors_of(f) for f in frames]}
                if meta["by_px"]:
                    pd["by_px"] = meta["by_px"]
                    if pose == "hop":
                        pd["no_reverse"] = True  # a hop drawn going backward: |t| steps it, never reversed
                if meta["blade"] is not None:
                    pd["blade"] = meta["blade"]
                data["poses"][pose] = pd
        FULL.mkdir(parents=True, exist_ok=True)
        front.save(FULL / f"body_front{tag}.png")  # the full cell sheets (tools); tools/r57d/pack57.py packs the game's atlases
        if tag == "_worn":  # the worn armour changes the hull only: its legs are the clean sheet's
            data["sheets"]["body_front_worn"] = "res://assets/bosses/wasteland/r57/body_front_worn.png"
            continue
        back.save(FULL / f"body_back{tag}.png")
        if tag:
            data["sheets"]["body_front_bare"] = "res://assets/bosses/wasteland/r57/body_front_bare.png"
            data["sheets"]["body_back_bare"] = "res://assets/bosses/wasteland/r57/body_back_bare.png"
    old = json.loads(DATA.read_text(encoding="utf-8")) if DATA.exists() else {}
    for k in ("turret", "turret_base", "pod", "plate", "vents", "blade", "muzzles", "pose_offsets", "rot_steps", "shed_plates", "fx", "eye", "packed", "wreck"):
        if k in old:
            data[k] = old[k]
    for k, v in old.get("sheets", {}).items():
        data["sheets"].setdefault(k, v)
    DATA.parent.mkdir(parents=True, exist_ok=True)
    DATA.write_text(json.dumps(data, indent=1), encoding="utf-8", newline="\n")


def sheet(clips: dict[str, list[Image.Image]], path: Path, scale: int) -> None:
    n = max(len(v) for v in clips.values())
    W = CW * n + 4 * (n + 1)
    H = (CH + 12) * len(clips) + 4
    g = Image.new("RGBA", (W, H), (44, 40, 52, 255))
    d = ImageDraw.Draw(g)
    y = 4
    for name, frames in clips.items():
        for i, f in enumerate(frames):
            g.alpha_composite(f.convert("RGBA"), (4 + i * (CW + 4), y))
            d.line([(4 + i * (CW + 4), y + OY), (4 + i * (CW + 4) + CW - 1, y + OY)], fill=(90, 84, 100, 255))
        d.text((6, y + CH), name, fill=(230, 230, 120, 255))
        y += CH + 12
    if scale != 1:
        g = g.resize((W * scale, H * scale), Image.NEAREST)
    g.save(path)


def main() -> None:
    opt = {a[2:].split("=")[0]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[1:] if a.startswith("--")}
    out = ROOT / opt.get("out", "proofs/r57/d/rig")
    m = Machine(out)
    res = bake_all(m)
    clips = {k: [f[0] for f in v[0]] for k, v in res.items()}
    sheet(clips, out / "poses_1x.png", 1)
    sheet(clips, out / "poses_3x.png", 3)
    import still55  # noqa: E402
    for k, v in res.items():
        b = v[0]
        st = still55.still([f[0] for f in b], [f[1] for f in b], [f[2] for f in b], m.names)
        print(f"{k:12s} drawings {len(b):2d} still-part {st['compared_px']:6d} px compared, {st['changed_px']} changed")
    if "export" in opt:
        mb = Machine(out / "bare", bare=True)
        res_b = bake_all(mb)
        mc = Machine(out / "cracked", bare=True, cracked=True)  # the bare sheet's plea row: the cracked hull (X1)
        pf = POSES["plea"]
        fr_c = pf[0](mc)
        res_b["plea"] = (mc.bake("plea", fr_c), fr_c, pf[1], {"loop_from": pf[2], "by_px": pf[3], "blade": pf[5]})
        wf = POSES["wreck"]
        fr_w = wf[0](mc)  # the collapse goes on with the cracked hull (no pop from the plea)
        res_b["wreck"] = (mc.bake("wreck", fr_w), fr_w, wf[1], {"loop_from": wf[2], "by_px": wf[3], "blade": wf[5]})
        sheet({k: [f[0] for f in v[0]] for k, v in res_b.items()}, out / "poses_bare_1x.png", 1)
        mw = Machine(out / "worn", worn=True)  # phase 2's worn armour (X7): the same poses, the hull variant only
        res_w = bake_all(mw)
        sheet({k: [f[0] for f in v[0]] for k, v in res_w.items()}, out / "poses_worn_1x.png", 1)
        export(m, res, res_b, res_w)
        print("exported", ASSETS, DATA)


if __name__ == "__main__":
    main()
