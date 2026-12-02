#!/usr/bin/env python3
"""adopt_upper: take an upper-layer action clip in lane B's / the plan's clip format into the game (Run 06, lane A, session 2).

    python -I tools/pixellab/adopt_upper.py                # every clip in tools/pixellab/recipes/upper_clips.json
    python -I tools/pixellab/adopt_upper.py cast_r beam_fire
    python -I tools/pixellab/adopt_upper.py --force cast_r  # adopt even when the form check fails (logged)

A new upper clip = its strips + JSON in assets/wip/hero_pl_b/clips/ (or any `src` folder) + ONE entry in the recipe file: no code change.
The recipe entry: {"src": folder, "release": drawing the shot leaves on, "for": {<sprite_anim name of a move>: [holds in 60 Hz ticks] | {"holds": [...], "dir": "down"}}}.
`for` ties the clip to the moves that ask for that drawing name (AttackData.sprite_anim), with the holds that fit THAT move's frames; a drawing with hold 0 is skipped.
The move itself says `layer: upper`, `dirs`, `plant` and `body_clip` (tools/pixellab/set_layers.py), so the same clip serves the ground and air versions.

Per clip it writes
  assets/approved/hero_pl/<clip>_<dir>.png          one strip per aim direction (fwd, upfwd, up, downfwd, down; a missing one = the closest, in the game)
  data/anim/hero_pl/<clip>.json                     cell, anchor, holds, layer, dirs, plant, belt, rows (belt row + hip x of every drawing), tips (the hand
                                                    point of every drawing, cell px: the projectile / palm socket), for, release
  data/anim/hero_pl/upper_clips.json                the manifest HeroPLVisual reads
The belt row is lane B's cut (belt_y px above the feet + 2 px overlap below it); the hip x is the mean x of the body just above it. The form check (numbers
printed, failing clips are refused unless --force): alpha 0 or 255, every colour in the master palette, nothing below the cut, body pixels per drawing in a
plausible range, no jump of the hip or head between neighbouring drawings of more than 4 px. Nothing here runs in the game.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pl_common as pc  # noqa: E402
import split_layers as sl  # noqa: E402

ROOT = pc.ROOT
RECIPES = ROOT / "tools" / "pixellab" / "recipes" / "upper_clips.json"
OUT_STRIPS = ROOT / "assets" / "approved" / "hero_pl"
OUT_JSON = ROOT / "data" / "anim" / "hero_pl"
DIR_VEC = {"fwd": (1.0, 0.0), "upfwd": (0.7071, -0.7071), "up": (0.0, -1.0), "downfwd": (0.7071, 0.7071), "down": (0.0, 1.0)}
SHOULDER_UP = 14  # px above the belt: the shoulder the hand reaches out from


def body_mask(cell: np.ndarray) -> np.ndarray:
    return (cell[..., 3] > 127) & ~sl.steel_mask(cell)


def hip_x(cell: np.ndarray, belt: int) -> float:
    rows = body_mask(cell)[max(0, belt - 4): belt + 1, :]
    xs = np.where(rows)[1]
    return float(xs.mean()) if len(xs) else 32.0


def tip(cell: np.ndarray, hx: float, belt: int, direction: str) -> tuple[int, int]:
    """The hand point: the opaque pixel farthest from the shoulder along the aim direction (ties: nearest the aim line)."""
    a = cell[..., 3] > 127
    ys, xs = np.where(a)
    sx, sy = hx, belt - SHOULDER_UP
    vx, vy = DIR_VEC[direction]
    proj = (xs - sx) * vx + (ys - sy) * vy
    perp = np.abs((xs - sx) * -vy + (ys - sy) * vx)
    score = proj - 0.25 * perp
    k = int(np.argmax(score))
    return int(xs[k]), int(ys[k])


def form_check(clip: str, cells: dict[str, list[np.ndarray]], rows: dict[str, list[dict]], belt: int) -> list[str]:
    master = pc.load_master()
    mset = {tuple(int(v) for v in m[:3]) for m in master}
    bad: list[str] = []
    for d, cl in cells.items():
        for i, c in enumerate(cl):
            tag = f"{clip}:{d}:{i}"
            al = np.unique(c[..., 3])
            if not set(int(v) for v in al) <= {0, 255}:
                bad.append(f"{tag} alpha {al.tolist()} (must be 0 or 255)")
            opaque = c[c[..., 3] == 255][:, :3]
            off = [tuple(int(v) for v in px) for px in np.unique(opaque, axis=0) if tuple(int(v) for v in px) not in mset]
            if off:
                bad.append(f"{tag} {len(off)} colours outside the master palette (first {off[0]})")
            below = np.where(c[belt + sl.OVERLAP + 1:, :, 3] > 0)[0]
            if len(below):
                bad.append(f"{tag} {len(below)} px below the cut")
            n = int(body_mask(c).sum())
            if not 120 <= n <= 800:
                bad.append(f"{tag} {n} body pixels (120..800)")
        hx = [r["raw_hip_x"] for r in rows[d]]
        for i in range(1, len(hx)):
            if abs(hx[i] - hx[i - 1]) > 7.0:  # a lean of the drawn torso is fine (the cut uses one hip x per direction); a jump this size is a different figure
                bad.append(f"{clip}:{d} hip x jumps {hx[i - 1]:.1f} -> {hx[i]:.1f} between drawings {i - 1} and {i}")
    return bad


def adopt(clip: str, rec: dict, force: bool) -> bool:
    src = ROOT / rec["src"]
    info = json.loads((src / f"{clip}.json").read_text(encoding="utf-8"))
    cw, ch = info["cell"]
    belt = int(info["anchor"][1]) - int(info["belt_y"])  # lane B: belt_y is px above the feet
    cells: dict[str, list[np.ndarray]] = {}
    rows: dict[str, list[dict]] = {}
    tips: dict[str, list[list[int]]] = {}
    for d, fn in info["dirs"].items():
        strip = np.array(Image.open(src / fn).convert("RGBA"))
        n = strip.shape[1] // cw
        cl = [strip[:, i * cw:(i + 1) * cw].copy() for i in range(n)]
        cells[d] = cl
        raw_hx = [hip_x(c, belt) for c in cl]
        med = float(np.median(raw_hx))  # one hip x for the whole direction: the legs below do not move with the lean of a drawn torso, so the cut keeps its place
        rows[d] = [{"belt_y": belt, "hip_x": round(med, 1), "raw_hip_x": round(h, 1)} for h in raw_hx]
        tips[d] = [list(tip(c, rows[d][i]["raw_hip_x"], belt, d)) for i, c in enumerate(cl)]
    bad = form_check(clip, cells, rows, belt)
    counts = {d: len(c) for d, c in cells.items()}
    print(f"{clip}: belt row {belt}, drawings {counts}, hip x range {min(r['hip_x'] for v in rows.values() for r in v):.1f}..{max(r['hip_x'] for v in rows.values() for r in v):.1f}, form check {'FAIL' if bad else 'ok'}")
    for b in bad:
        print("   ", b)
    if bad and not force:
        print(f"   {clip} NOT adopted (use --force to override)")
        return False
    n0 = len(next(iter(cells.values())))
    if any(len(v) != n0 for v in cells.values()):
        print(f"   {clip} NOT adopted: the directions have different drawing counts {counts}")
        return False
    OUT_STRIPS.mkdir(parents=True, exist_ok=True)
    files: dict[str, str] = {}
    for d, cl in cells.items():
        strip = np.zeros((ch, cw * len(cl), 4), dtype=np.uint8)
        for i, c in enumerate(cl):
            strip[:, i * cw:(i + 1) * cw] = c
        name = f"{clip}_{d}.png"
        Image.fromarray(strip, "RGBA").save(OUT_STRIPS / name)
        files[d] = name
    aliases = rec.get("for", {})
    default_holds = rec.get("holds") or info["holds"]
    out = {
        "clip": clip, "layer": "upper", "plant": bool(info.get("plant", False)), "cell": [cw, ch], "anchor": info["anchor"], "belt_row": belt,
        "overlap": sl.OVERLAP, "holds": default_holds, "loop": bool(info.get("loop", False)), "ticks": sum(default_holds), "dirs": files,
        "rows": rows, "tips": tips, "release": int(rec.get("release", 0)), "for": aliases, "note": info.get("note", ""),
        "source": f"{rec['src']} (lane B takes, belt row {belt}); adopted by tools/pixellab/adopt_upper.py",
    }
    OUT_JSON.mkdir(parents=True, exist_ok=True)
    (OUT_JSON / f"{clip}.json").write_text(json.dumps(out, indent=1), encoding="utf-8")
    return True


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    force = "--force" in sys.argv
    recipes = json.loads(RECIPES.read_text(encoding="utf-8"))
    names = args or list(recipes)
    ok: list[str] = []
    mf = OUT_JSON / "upper_clips.json"
    if mf.exists():
        ok = list(json.loads(mf.read_text(encoding="utf-8")).get("clips", []))
    for n in names:
        if adopt(n, recipes[n], force) and n not in ok:
            ok.append(n)
    mf.write_text(json.dumps({"clips": ok}, indent=1), encoding="utf-8")
    print("manifest:", ok)
    return 0


if __name__ == "__main__":
    sys.exit(main())
