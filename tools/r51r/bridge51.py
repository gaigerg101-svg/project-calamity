"""Run 51 R: transition BRIDGES x_<from>_<to> on the rigs (the approved drawings' own pixels moved by parts; never a redraw), into
assets/bosses/rimefang_r51/, listed in assets/bosses/rimefang_r51/index.json "clips" (RimefangClips.resolve serves them).

A bridge's drawings are INDEXED AS its <to> clip's: bridge drawing i stands in for <to>'s drawing i (every caller's frame stays right), and its last
drawing (index "drawn") is <to>'s own drawing, so the hand-back is exact. Its JSON is <to>'s contract cut to drawn + 1 drawings.

  python tools/r51r/bridge51.py pounce_flight [--stage]     build one bridge (+ its _red twin when <to> has one)
  python tools/r51r/bridge51.py measure pounce_flight        the pop chain (Hausdorff px, as tools/r51/pop_finder.py) from <from>'s drawings
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r49r"))
sys.path.insert(0, str(ROOT / "tools/r50r"))
sys.path.insert(0, str(HERE))
import clip49  # noqa: E402
import clip50  # noqa: E402
import tracks50  # noqa: E402

OUT = ROOT / "assets/bosses/rimefang_r51"
STAGE = HERE / "staged"
DIRS = ["rimefang_r51", "rimefang_r50", "rimefang_r49", "rimefang_r47", "rimefang_r46"]
COLS = 64  # drawings per sheet row (16384 px at 256 px cells)


# ---------------------------------------------------------------- clips as the game reads them
def find(name: str, skip_r51: bool = True) -> Path:
    for d in DIRS:
        if skip_r51 and d == "rimefang_r51":
            continue
        p = ROOT / "assets/bosses" / d / f"{name}.json"
        if p.exists():
            return p
    raise SystemExit(f"no clip {name}")


def load(name: str, skip_r51: bool = True) -> tuple[list[np.ndarray], dict]:
    p = find(name, skip_r51)
    d = json.loads(p.read_text(encoding="utf-8"))
    im = np.array(Image.open(p.with_suffix(".png")).convert("RGBA"))
    cw, ch = d["cell"]
    cols = max(1, im.shape[1] // cw)
    fr = [im[(f // cols) * ch:(f // cols + 1) * ch, (f % cols) * cw:(f % cols + 1) * cw].copy() for f in range(int(d["frames"]))]
    return fr, d


def sheet(frames: list[np.ndarray]) -> np.ndarray:
    ch, cw = frames[0].shape[:2]
    cols = min(COLS, 16384 // cw, len(frames))  # never wider than Godot's 16384 px (RimefangClips.region reads cols = width / cell.x)
    rows = (len(frames) + cols - 1) // cols
    out = np.zeros((rows * ch, cols * cw, 4), np.uint8)
    for i, f in enumerate(frames):
        out[(i // cols) * ch:(i // cols + 1) * ch, (i % cols) * cw:(i % cols + 1) * cw] = f
    return out


# ---------------------------------------------------------------- the pop measure (tools/r51/pop_finder.py's, on cells at offsets)
def hd(a: np.ndarray, oa: tuple[int, int], b: np.ndarray, ob: tuple[int, int]) -> float:
    ma, mb = a[..., 3] > 0, b[..., 3] > 0
    xa, ya = oa
    xb, yb = ob
    x0, y0 = min(xa, xb), min(ya, yb)
    x1, y1 = max(xa + ma.shape[1], xb + mb.shape[1]), max(ya + ma.shape[0], yb + mb.shape[0])
    A = np.zeros((y1 - y0, x1 - x0), bool)
    B = np.zeros_like(A)
    A[ya - y0:ya - y0 + ma.shape[0], xa - x0:xa - x0 + ma.shape[1]] = ma
    B[yb - y0:yb - y0 + mb.shape[0], xb - x0:xb - x0 + mb.shape[1]] = mb
    if not A.any() or not B.any():
        return 0.0
    ea = A & ~ndimage.binary_erosion(A)
    eb = B & ~ndimage.binary_erosion(B)
    return float(max(ndimage.distance_transform_edt(~eb)[ea].max(), ndimage.distance_transform_edt(~ea)[eb].max()))


# ---------------------------------------------------------------- the bridges
def _fl(*a, **k) -> dict:
    return tracks50._fl(*a, **k)


def pounce_flight() -> dict:
    """The coil's launch into the flight (Run 50: the prone coil cut straight onto the flight's launch drawing, 52 px at game speed, every pounce).
    Two drawings stand in for the flight's launch drawings 0-1: (0) still the PRONE drawing, the push-off: the haunches drive up and forward (the root
    turned nose-down a little more, then lifted), the hind leg straightening back, the fore leg reaching forward, the head coming up; (1) the CUT by parts
    onto the leap drawing's jointed rig, compact: the legs still folded (fore legs tucked back under the chest, hind legs bent under the hips), the body
    low and nose-up; then the flight's own drawing 2 (the hand-back). The flight's 3 launch ticks keep their length."""
    poses = {}
    rig_of = {}
    poses[0] = {"__root": {"rot": -6.0, "dx": 12, "dy": -12, "pivot": [150, 146]}, "torso": {"rot": 0.0}, "head": {"rot": -7.0}, "jaw": {"rot": 8.0},
                "nf": {"rot": -24.0}, "crest": {"rot": 2.0}, "tail": {"rot": 14.0}, "nh": {"rot": 22.0}}
    rig_of[0] = "prone"
    poses[1] = _fl(-12.0, 10.0, head=6.0, jaw=8.0, t1=8.0, t5=30.0,
                   legs={"nf": (30.0, -40.0), "ff": (28.0, -38.0), "nh": (-30.0, 30.0), "fh": (-28.0, 28.0)})
    rig_of[1] = "leap50"
    return {"from": ["pounce", "coil"], "from_frames": {"pounce": [9, 16], "coil": [0, 7]}, "to": "flight", "poses": poses, "rig_of": rig_of,
            "offsets": [(6, -5), (11, -10), (16, -14), (21, -17)], "from_cells": [("pounce", 13), ("pounce", 15), ("coil", 3)]}


def idle_flight() -> dict:
    """The standing idle straight into a flight (a bare bound: 47-48 px at game speed, standing tall -> the leap's stretch, sometimes with a turn).
    Two drawings stand in for the flight's launch drawings 0-1: (0) the pounce's own standing crouch (its drawing 4: the same rig bake, borrowed as is),
    (1) the compact leap of x_pounce_flight (the leap drawing's jointed rig, legs folded, nose-up); then the flight's own drawing 2."""
    # (01:50) also from the turn's last drawing and the flinch (both stand on the standing rig: turn d11 -> flight d0 was 46.5 px, flinch -> flight 45.4)
    return {"from": ["idle", "turn", "flinch"], "to": "flight", "cells": {0: ("pounce", 4)}, "poses": {1: pounce_flight()["poses"][1]}, "rig_of": {1: "leap50"},
            "offsets": [(7, -5), (16, -9), (24, -14), (33, -18)],
            "from_cells": [("idle", 4), ("idle", 4, True), ("idle", 40), ("idle", 40, True), ("turn", 11), ("flinch", 7), ("flinch", 8)]}


def plea_death() -> dict:
    """The killing blow while he LIES in the plea (Q's audit 3: plea:0 lying -> death:0 STANDING in one tick, then he fell again over death 4-16). 18
    drawings stand in for the death's standing part and its cut (its drawings 0-17) on the PRONE drawing he already lies on: the blow jolts him (the head
    thrown back, the jaw open, the crest and the tail flaring, the body lifting 2 px), then everything settles into the death's own lying pose."""
    import math
    import tracks49  # noqa: E402
    pp = tracks49._pp
    a = {"torso": 0.0, "head": -3.0, "jaw": 3.0, "nf": -3.0, "crest": 1.0, "tail": 6.0, "dy": -1.0}  # the plea's lying pose (its breathing's middle)
    b = {"torso": -2.0, "head": -2.0, "jaw": 12.0, "nf": 0.0, "crest": 0.0, "tail": 0.0, "dy": -2.0}  # death drawing 17
    kick = {"torso": -4.0, "head": -10.0, "jaw": 12.0, "nf": -6.0, "crest": 6.0, "tail": 12.0, "dy": -2.0}
    n = 18  # through the death's drawing 17 too: its own carries the standing rig's ghost (the cut it makes from standing), wrong from lying
    poses, rig_of = {}, {}
    for i in range(n):
        u = i / (n - 1)
        e = u * u * (3 - 2 * u)
        j = math.exp(-i / 3.0) * (1.0 if i > 0 else 0.6)
        v = {k: a[k] + (b[k] - a[k]) * e + kick[k] * j for k in a}
        poses[i] = pp(torso=v["torso"], head=v["head"], jaw=v["jaw"], nf=v["nf"], crest=v["crest"], tail=v["tail"], dy=round(v["dy"]))
        rig_of[i] = "prone"
    return {"from": ["plea", "plea_in"], "to": "death", "poses": poses, "rig_of": rig_of, "offsets": [(0, 0)] * (n + 1),
            "from_cells": [("plea", 0), ("plea", 10), ("plea_in", 59)]}


BRIDGES = {"pounce_flight": pounce_flight, "idle_flight": idle_flight, "plea_death": plea_death}


def build(name: str) -> tuple[list[np.ndarray], list[dict], list, dict]:
    spec = BRIDGES[name]()
    cells = spec.get("cells", {})
    n = len(spec["poses"]) + len(cells)
    ids = sorted(spec["poses"])
    m = len(ids)
    sp = {"segments": [[1] * m], "rig_of": {k: spec["rig_of"][i] for k, i in enumerate(ids)}, "second_poses": {k: spec["poses"][i] for k, i in enumerate(ids)},
          "events": {"tell_end": 0, "strike_on": 0, "strike_off": m - 1, "recover_end": m - 1}, "tempo": {"first": [m], "learned": [m]}, "no_ground": True}
    baked, info, bposes = clip50.build(sp) if m else ([], {"rigs": []}, [])
    frames: list = [None] * n
    poses: list = [None] * n
    rigs: list = [None] * n
    for k, i in enumerate(ids):
        frames[i], poses[i], rigs[i] = baked[k], bposes[k], info["rigs"][k]
    for i, (cn, cf) in cells.items():  # a drawing borrowed as is from another rig clip (the same approved pixels), its socket with it
        fr, d = load(cn)
        frames[i], poses[i], rigs[i] = fr[cf], {"__socket": d["sockets"][cf]}, None
    return frames, poses, rigs, spec


def measure(name: str, frames: list[np.ndarray] | None = None) -> list[str]:
    spec = BRIDGES[name]()
    if frames is None:
        frames, _, _, spec = build(name)
    to_fr, to_d = load(spec["to"])
    n = len(frames)
    offs = spec["offsets"]
    lines = []
    for fc in spec["from_cells"]:
        fn, ff = fc[0], fc[1]
        src = load(fn)[0][ff]
        if len(fc) > 2 and fc[2]:
            src = np.ascontiguousarray(src[:, ::-1])  # the <from> drawing facing the other way (a turn and a leap in one tick)
            fn = fn + "(flipped)"
        chain = [src] + frames + [to_fr[n]]
        oo = [(0, 0)] + list(offs[:n + 1])
        hs = [hd(chain[i], oo[i], chain[i + 1], oo[i + 1]) for i in range(len(chain) - 1)]
        old = [hd(src, (0, 0), to_fr[0], offs[0])] + [hd(to_fr[i], offs[i], to_fr[i + 1], offs[i + 1]) for i in range(n)]
        lines.append(f"  {fn} d{ff} -> x_{name} ({n} drawings) -> {spec['to']} d{n}: " + " ".join(f"{h:.1f}" for h in hs) + f"   (Run 50: " + " ".join(f"{h:.1f}" for h in old) + ")")
    return lines


def write(name: str, frames: list[np.ndarray], poses: list[dict], rigs: list, spec: dict, stage: bool = False) -> Path:
    out = STAGE if stage else OUT
    out.mkdir(parents=True, exist_ok=True)
    bid = f"x_{name}"
    to = spec["to"]
    to_fr, to_d = load(to)
    n = len(frames)
    # the whole <to> clip past the bridge's own drawings (its drawing n on): a bridge entered on a later <to> drawing (a caller that starts <to> midway)
    # still shows the right pixels, and the game reads the bridge as <to> (RimefangClips.clip: id = <to>, r51_id = the bridge)
    cells = list(frames) + list(to_fr[n:])
    Image.fromarray(sheet(cells)).save(out / f"{bid}.png")
    socks = [poses[i]["__socket"] if "__socket" in poses[i] else clip49.sockets_for(rigs[i], poses[i], frames[i], 0) for i in range(n)] + list(to_d["sockets"][n:])
    meta = {k: v for k, v in to_d.items() if k not in ("spec", "source")}
    meta.update({"frames": len(cells), "sockets": socks,
                 "bridge": {"from": spec["from"], "to": to, "drawn": n}, "spec": f"tools/r51r/bridge51.py:{name}",
                 "source": "rig bake of the approved drawings (tools/r51r/bridge51.py, Run 51 R): a bridge indexed as its <to> clip's drawings, then <to> itself"})
    (out / f"{bid}.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8", newline="\n")
    tags = [t for t in ("red", "gold") if (find(f"{to}_{t}").exists() if _has(f"{to}_{t}") else False)]
    if tags:
        sys.path.insert(0, str(ROOT / "tools/r45b"))
        import recolour_clip as RC  # noqa: E402
        a = np.array(Image.open(out / f"{bid}.png").convert("RGBA"))
        for tag in tags:
            img = RC.recolour(a, RC.RAMPS[tag])
            # the hand-back drawing is <to>'s own twin's drawing (the recolour of a rig bake matches it; take the shipped pixels exactly)
            tw_fr, _ = load(f"{to}_{tag}")
            ch, cw = cells[0].shape[:2]
            cols = max(1, img.shape[1] // cw)
            for q in range(n, len(cells)):
                img[(q // cols) * ch:(q // cols + 1) * ch, (q % cols) * cw:(q % cols + 1) * cw] = tw_fr[q]
            Image.fromarray(img).save(out / f"{bid}_{tag}.png")
            subprocess.run([sys.executable, str(ROOT / "tools/r46a/snap_palette.py"), str(out / f"{bid}_{tag}.png")], check=True, capture_output=True)
            shutil.copy(out / f"{bid}.json", out / f"{bid}_{tag}.json")
    if not stage:
        ix_p = out / "index.json"
        ix = json.loads(ix_p.read_text(encoding="utf-8")) if ix_p.exists() else {"clips": {}, "twins": {}}
        ff = spec.get("from_frames", {})
        ix["clips"][bid] = {"from": spec["from"], "to": to, "drawn": n}
        if ff:
            ix["clips"][bid]["from_frames_by"] = ff
        ix_p.write_text(json.dumps(ix, indent=1) + "\n", encoding="utf-8", newline="\n")
    return out


def _has(name: str) -> bool:
    try:
        find(name)
        return True
    except SystemExit:
        return False


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if args and args[0] == "measure":
        for nm in args[1:]:
            print("\n".join(measure(nm)))
        return
    for nm in args:
        frames, poses, rigs, spec = build(nm)
        out = write(nm, frames, poses, rigs, spec, "--stage" in sys.argv)
        print(f"x_{nm}: {len(frames)} drawings + the hand-back -> {out}")
        print("\n".join(measure(nm, frames)))


if __name__ == "__main__":
    main()
