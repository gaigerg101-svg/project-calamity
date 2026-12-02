"""Run 49 R: build a Rimefang clip on the rig. A clip spec = tracks (rig46 format: Track keys per tick) + segments of drawings with holds.

  python tools/r49r/clip49.py rake1            -> assets/bosses/rimefang_r49/rake1{,_red,_gold}.{png,json}, proofs/r49/r/rake1_*.png

Each drawing is the pose at the START tick of its hold (the pose sampled at tick t), converted keypoints -> part transforms (rig_pose.py)
and baked by bake.py. The clip JSON is Run 46's contract (cell, frames, holds, events, origin/ground_y/anchor_x, sockets).
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake  # noqa: E402
import rig_pose  # noqa: E402

ROOT = bake.ROOT
sys.path.insert(0, str(ROOT / "tools/r46a"))
import rig46  # noqa: E402
import rimefang_motion as rm  # noqa: E402

OUT = ROOT / "assets/bosses/rimefang_r49"
SOCK0 = {"back_anchor": [108, 63], "mouth": [217, 97], "eye": [203, 76], "tail_root": [54, 95]}
SOCK_PART = {"back_anchor": "hips", "mouth": "head", "eye": "head", "tail_root": "t5"}
GROUND_Y, ANCHOR_X = 146, 128


def sockets_for(rig: bake.Rig, pose: dict, frame: np.ndarray, dy: int = 0) -> dict[str, list[int]]:
    m = frame[..., 3] > 0
    ys, xs = np.where(m)
    out: dict[str, list[int]] = {}
    ox, oy = getattr(rig, "offset", (0, 0))
    sp = getattr(rig, "sock_part", SOCK_PART)
    for k, xy in getattr(rig, "sock0", SOCK0).items():
        x, y = rig.point(sp[k], (float(xy[0]), float(xy[1])), pose)
        x, y = x + ox, y + oy + dy
        x, y = int(round(x)), int(round(y))
        x, y = int(np.clip(x, 0, m.shape[1] - 1)), int(np.clip(y, 0, m.shape[0] - 1))
        if not m[y, x] and len(xs):
            i = int(((xs - x) ** 2 + (ys - y) ** 2).argmin())
            x, y = int(xs[i]), int(ys[i])
        out[k] = [x, y]
    return out


def arc_smear(rig: bake.Rig, fr: np.ndarray, parts: dict, ar: dict, tracks: dict, joint: str = "paw_near_front", lead: tuple[float, float] = (7.0, 3.0)) -> np.ndarray:
    """A crescent through the paw's positions between ticks ar["from"] and ar["to"]: solid pixels, 1 px at the old end growing to 3 px at the paw, the outer
    ring the ramp's mid ice colour and a 1 px bright core; painted over the body, then the moving arm is painted on top again."""
    from PIL import Image, ImageDraw
    n = 40
    # a smooth crescent: a quadratic Bezier through the paw's first, middle and last position of the sweep (the tracks are piecewise linear: a polyline would show the keys' corners)
    def at(t: float) -> np.ndarray:
        P = rig46.pose_from(tracks, t).p[joint]
        return np.array([float(P[0]) + lead[0] + rig.offset[0] if hasattr(rig, "offset") else float(P[0]) + lead[0], float(P[1]) + lead[1] + (rig.offset[1] if hasattr(rig, "offset") else 0)])
    p0, pm, p1 = at(ar["from"]), at(0.5 * (ar["from"] + ar["to"])), at(ar["to"])
    c = 2.0 * pm - 0.5 * (p0 + p1)
    pts = []
    for k in range(n + 1):
        u = k / n
        q = (1 - u) ** 2 * p0 + 2 * (1 - u) * u * c + u * u * p1
        pts.append((float(q[0]), float(q[1])))
    H, W = fr.shape[:2]
    outer = Image.new("L", (W, H), 0)
    core = Image.new("L", (W, H), 0)
    do, dc = ImageDraw.Draw(outer), ImageDraw.Draw(core)
    for k in range(n):
        w = 2 + int(round(2.0 * (k / (n - 1)) ** 1.3))
        do.line([pts[k], pts[k + 1]], fill=255, width=w)
        if w >= 3:
            dc.line([pts[k], pts[k + 1]], fill=255, width=1)  # the bright core on the thick half
    mo, mc = np.array(outer) > 0, np.array(core) > 0
    out = fr.copy()
    out[mo] = (181, 180, 208, 255)
    out[mc] = (208, 200, 255, 255)
    arm = rig.render(parts, canvas=(W, H), offset=getattr(rig, "offset", (0, 0)), only=["nf_up", "nf_lo", "nf_paw"])
    m = arm[..., 3] > 0
    out[m] = arm[m]
    return out


def smear(rig: bake.Rig, fr: np.ndarray, sm: dict, tracks: dict) -> np.ndarray:
    """sm = {"parts": [...], "ticks": [older ... newer sample ticks], "colour": [r, g, b]}: ghosts of those parts at earlier ticks, ordered-dithered
    (the older the sparser: 25 %, 50 %), under the current drawing. Pixels exactly on the palette colour `colour`."""
    out = fr.copy()
    H, W = fr.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    ticks = sm["ticks"]
    col = np.array(sm.get("colour", [181, 180, 208]) + [255], np.uint8)
    for k, tk in enumerate(ticks):
        pz = rig46.pose_from(tracks, float(tk))
        parts = {a: dict(b) for a, b in rig_pose.convert(pz.p, {"parts": rig.parts}).items()}
        g = rig.render(parts, only=sm["parts"])
        m = (g[..., 3] > 0) & (out[..., 3] == 0)
        dens = (k + 1) / (len(ticks) + 1)  # older ghost = sparser
        pat = ((xx + yy) % 2 == 0) if dens >= 0.5 else ((xx % 2 == 0) & (yy % 2 == 0))
        sel = m & pat
        out[sel] = col
    return out


LEAP_DIR = ROOT / "tools/r49r/rig_leap"
WALL_DIR = ROOT / "tools/r49r/rig_wall"
WALL_SOCK = {"back_anchor": [72, 64], "mouth": [124, 30], "eye": [112, 24], "tail_root": [40, 168]}
PRONE_DIR = ROOT / "tools/r49r/rig_prone"
PRONE_SOCK = {"back_anchor": [118, 90], "mouth": [222, 136], "eye": [206, 124], "tail_root": [38, 108]}
SLAM_DIR = ROOT / "tools/r49r/rig_slam"
SLAM_SOCK = {"back_anchor": [102, 140], "mouth": [152, 106], "eye": [148, 90], "tail_root": [18, 198]}
REAR_DIR = ROOT / "tools/r49r/rig_rear"
REAR_SOCK = {"back_anchor": [100, 124], "mouth": [144, 82], "eye": [134, 66], "tail_root": [34, 192]}
LEAP_SOCK = {"back_anchor": [124, 66], "mouth": [226, 100], "eye": [206, 80], "tail_root": [40, 98]}


def load_rigs() -> dict[str, bake.Rig]:
    stand = bake.Rig()
    out = {"stand": stand}
    if (LEAP_DIR / "rig.json").exists():
        lp = bake.Rig(LEAP_DIR)
        lp.sock0 = LEAP_SOCK
        out["leap"] = lp
    if (WALL_DIR / "rig.json").exists():
        wl = bake.Rig(WALL_DIR)
        wl.sock0 = WALL_SOCK
        wl.sock_part = {"back_anchor": "torso", "mouth": "head", "eye": "head", "tail_root": "tail"}
        out["wall"] = wl
    if (PRONE_DIR / "rig.json").exists():
        pr = bake.Rig(PRONE_DIR)
        pr.sock0 = PRONE_SOCK
        pr.sock_part = {"back_anchor": "hips", "mouth": "head", "eye": "head", "tail_root": "tail"}
        out["prone"] = pr
    if (SLAM_DIR / "rig.json").exists():
        sl = bake.Rig(SLAM_DIR)
        sl.sock0 = SLAM_SOCK
        sl.sock_part = {"back_anchor": "hips", "mouth": "head", "eye": "head", "tail_root": "tail"}
        out["slam"] = sl
    if (REAR_DIR / "rig.json").exists():
        rr = bake.Rig(REAR_DIR)
        rr.sock0 = REAR_SOCK
        rr.sock_part = {"back_anchor": "hips", "mouth": "head", "eye": "head", "tail_root": "tail"}
        out["rear"] = rr
    return out


def build(spec: dict, rig: bake.Rig | None = None) -> tuple[list[np.ndarray], dict, list[dict]]:
    rig = rig or bake.Rig()
    rigs = load_rigs() if spec.get("rig_of") else {"stand": rig}
    used: list[bake.Rig] = []
    tracks = spec.get("tracks", {})
    ticks: list[float] = []
    holds: list[int] = []
    for seg in spec["segments"]:  # (holds list)
        for h in seg:
            ticks.append(float(sum(holds)))
            holds.append(int(h))
    frames: list[np.ndarray] = []
    poses: list[dict] = []
    shifts: list[int] = []
    for i, t in enumerate(ticks):
        tt = t + spec.get("sample_shift", {}).get(i, 0.0)
        which = spec.get("rig_of", {}).get(i, "stand")  # a second drawing's parts (the leap, the ball, the rear-up) cross in by parts
        rg = rigs[which]
        if "offsets" in spec:
            rg.offset = tuple(spec["offsets"].get(which, (0, 0)))
        used.append(rg)
        if which != "stand":
            parts = {k: dict(v) for k, v in spec["second_poses"][i].items()}
        elif "part_poses" in spec:  # hand-keyed part transforms (the ball): {part: {rot, dx, dy, sx, sy}, "__root": {...}}
            parts = {k: dict(v) for k, v in spec["part_poses"][i].items()}
        else:
            pz = spec["pose_list"][i] if "pose_list" in spec else rig46.pose_from(tracks, tt)
            parts = rig_pose.convert(pz.p, {"parts": rig.parts})
            parts = {k: dict(v) for k, v in parts.items()}
        for nm, extra in spec.get("extra", {}).get(i, {}).items():  # hand-added part rotation / squash on a drawing
            d = parts.setdefault(nm, {"rot": 0.0, "dx": 0.0, "dy": 0.0})
            for kk, vv in extra.items():
                d[kk] = (d.get(kk, 0.0) + vv) if kk in ("rot", "dx", "dy") else vv
        poses.append(parts)
        fr = rg.render(parts, canvas=tuple(spec["canvas"]) if "canvas" in spec else None, offset=getattr(rg, "offset", (0, 0)))
        ar = spec.get("arc", {}).get(i)
        if ar:  # a clean crescent along the paw's path in front of the body, the moving arm drawn on top
            fr = arc_smear(rg, fr, parts, ar, tracks)
        sm = spec.get("smear", {}).get(i)
        if sm:  # a dithered pale smear of the moving limb along its arc, painted BEHIND the body (never over it)
            fr = smear(rg, fr, sm, tracks)
        # feet on the ground line (the lowest opaque pixel of the four paws), minus nothing: the body's drop is in the tracks
        # the feet line: a drawing whose lowest pixel is BELOW ground_y sinks into the floor (a limb swung past the line, a breathing dy): lift it by the excess (never push one down:
        # airborne drawings stay airborne). The sockets are shifted with it in write().
        g = None if spec.get("no_ground") else spec.get("ground", (GROUND_Y + 88) if fr.shape[0] == 240 else GROUND_Y)
        sh = 0
        if g is not None:
            rows = np.where((fr[..., 3] > 0).any(1))[0]
            if len(rows) and int(rows.max()) > g:
                sh = int(rows.max()) - g
                fr = np.roll(fr, -sh, axis=0)
                fr[-sh:] = 0
        shifts.append(-sh)
        frames.append(fr)
    return frames, {"holds": holds, "ticks": ticks, "rigs": used, "shifts": shifts}, poses


def write(name: str, frames: list[np.ndarray], holds: list[int], events: dict, poses: list[dict], rig: "bake.Rig | list[bake.Rig]", shifts: list[int] | None = None, extra: dict | None = None, kind: str = "motion", tempo: dict | None = None) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    cw, ch = (frames[0].shape[1], frames[0].shape[0])
    strip = np.zeros((ch, cw * len(frames), 4), np.uint8)
    for i, f in enumerate(frames):
        strip[:, i * cw:(i + 1) * cw] = f
    Image.fromarray(strip).save(OUT / f"{name}.png")
    rl = rig if isinstance(rig, list) else [rig] * len(frames)
    socks = [sockets_for(rl[i], poses[i], frames[i], (shifts[i] if shifts else 0)) for i in range(len(frames))]
    meta = {"cell": [cw, ch], "frames": len(frames), "holds": holds, "events": events, "origin": "feet", "ground_y": (GROUND_Y + 88 if ch == 240 else GROUND_Y), "anchor_x": ANCHOR_X,
            "sockets": socks, "source": "rig bake of the approved drawing (tools/r49r/clip49.py, Run 49 R)", "kind": kind}
    if tempo:
        meta["tempo"] = tempo
    if extra:
        meta.update(extra)
    (OUT / f"{name}.json").write_text(json.dumps(meta, separators=(",", ":")))


def twins(name: str) -> None:
    sys.path.insert(0, str(ROOT / "tools/r45b"))
    import recolour_clip as RC  # noqa: E402
    import subprocess
    a = np.array(Image.open(OUT / f"{name}.png").convert("RGBA"))
    for tag in ("red", "gold"):
        img = RC.recolour(a, RC.RAMPS[tag])
        Image.fromarray(img).save(OUT / f"{name}_{tag}.png")
        subprocess.run([sys.executable, str(ROOT / "tools/r46a/snap_palette.py"), str(OUT / f"{name}_{tag}.png")], check=True, capture_output=True)
        shutil.copy(OUT / f"{name}.json", OUT / f"{name}_{tag}.json")
