#!/usr/bin/env python3
"""form_check: the form lock for PixelLab hero clips (Run 05 rule 13). Failing takes are rejected and logged.

    python -I tools/pixellab/form_check.py <frames dir or png files...> [--kind idle|run|attack|air] [--json out.json]

Checks (each returns a number so the log and the proof page can print it):
  height     body height (head top to feet, the blade excluded) 48 +/- 2 px for idle; run 42..50 (a stride crouches);
             attacks may crouch or lunge or raise the sword arm (kind attack: 34..62, a straight raised arm adds about 10 px above the head); air: 28..56; down (death, lying on the ground): 10..56 (tucked legs: head to the lowest boot is about 30 px)
  baseline   the lowest opaque row is the same in every frame (ground kinds: idle, attack: 0 px; run: 5 px, its flight drawings bounce)
  palette    share of opaque pixels whose colour is in the 48-colour master (after the snap it is 100%)
  histogram  colour histogram intersection with the idle key (1.0 = same mix of master colours); floor 0.55 against the idle key snapped the same way as the clips (the cloth lift cancels out, A-s2)
  jump       frame to frame change in pixel count <= 25% and in centre of mass <= 2 px (idle and run only; attack and air
             report the numbers but do not fail, a swing legitimately moves more)
  alpha      every alpha is 0 or 255
Nothing here runs in the game.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pl_common as pc  # noqa: E402

# The blade is the lightest cream / steel family; it is excluded from the body height (a raised sword adds 20 px).
BLADE_HEX = ("#b5b4d0", "#f8f2e0", "#d9cbb0", "#f4eee0", "#d0c8ff")
HEIGHT_RULES = {"idle": (46, 50), "run": (42, 50), "attack": (34, 62), "air": (28, 56), "down": (10, 56)}
# a run bounces: its flight drawings sit higher than the planted ones (PixelLab run v2: 4-5 px). Every other ground kind has to be exact.
BASELINE_TOL = {"idle": 0, "run": 5, "attack": 0}
GROUND_KINDS = ("idle", "run", "attack")
HIST_FLOOR = 0.55  # A-s2 cloth lift: main asked for 0.45 because the lifted cloth (pl_common.CLOTH_LIFT 0.05) drops the match to the raw dark idle key to 0.45-0.53. Done better: the reference is now the idle key put through the SAME snap (lift included), so the lift no longer costs anything (idle 0.95, run 0.85, hit 1 0.83) and the floor stays 0.55 (stricter than 0.45)
COUNT_JUMP = 0.25
CENTRE_JUMP = 2.0


def _blade_mask(f: np.ndarray) -> np.ndarray:
    rgb = f[..., :3].astype(int)
    m = np.zeros(f.shape[:2], dtype=bool)
    for h in BLADE_HEX:
        r, g, b = pc.hex_to_rgb(h)
        m |= (np.abs(rgb[..., 0] - r) + np.abs(rgb[..., 1] - g) + np.abs(rgb[..., 2] - b)) <= 24
    return m & (f[..., 3] == 255)


def _erode(m: np.ndarray) -> np.ndarray:
    pad = np.pad(m, 1)
    out = np.ones_like(m)
    h, w = m.shape
    for dy in (0, 1, 2):
        for dx in (0, 1, 2):
            out &= pad[dy:dy + h, dx:dx + w]
    return out


def _dilate(m: np.ndarray) -> np.ndarray:
    pad = np.pad(m, 1)
    out = np.zeros_like(m)
    h, w = m.shape
    for dy in (0, 1, 2):
        for dx in (0, 1, 2):
            out |= pad[dy:dy + h, dx:dx + w]
    return out


def body_mask(f: np.ndarray) -> np.ndarray:
    """The body without the blade: a 3x3 morphological opening removes every line 2 px thick or less (the blade, spiky hair
    tips), and the blade-coloured pixels are dropped as well. Head, torso, legs and arms are thicker and survive."""
    m = (f[..., 3] == 255) & ~_blade_mask(f)
    return _dilate(_erode(m)) & m


def body_height(f: np.ndarray) -> int:
    ys = np.where(body_mask(f).any(axis=1))[0]
    return int(ys.max() - ys.min() + 1) if len(ys) else 0


def colour_hist(frames: list[np.ndarray], master: np.ndarray) -> np.ndarray:
    h = np.zeros(len(master), dtype=np.float64)
    for f in frames:
        idx = pc.snap_index(f, master)
        h += np.bincount(idx[idx >= 0], minlength=len(master))
    s = h.sum()
    return h / s if s else h


def exact_palette_share(f: np.ndarray, master: np.ndarray) -> float:
    op = f[..., 3] == 255
    if not op.any():
        return 1.0
    mset = {tuple(int(v) for v in c) for c in master}
    px = f[op][:, :3]
    return float(np.mean([tuple(int(v) for v in p) in mset for p in px]))


def centre(f: np.ndarray) -> tuple[float, float]:
    ys, xs = np.where(f[..., 3] == 255)
    return float(xs.mean()), float(ys.mean())


def check_frames(frames: list[np.ndarray], kind: str = "attack", idle: np.ndarray | None = None,
                 loop: bool = False) -> dict:
    """Returns {"pass": bool, "fails": [str], "per_frame": [...], "summary": {...}}."""
    master = pc.load_master()
    if idle is None:
        idle = pc.snap_hero(np.array(__import__("PIL.Image", fromlist=["Image"]).open(pc.IDLE_KEY).convert("RGBA")))  # same snap (and cloth lift) as the clips
    fails: list[str] = []
    per = []
    lo, hi = HEIGHT_RULES[kind]
    ground = kind in GROUND_KINDS
    for i, f in enumerate(frames):
        a = f[..., 3]
        bb = pc.bbox(f)
        row = {"frame": i, "alpha_ok": bool(np.all((a == 0) | (a == 255)))}
        if bb is None:
            row.update(height=0, bottom=-1, count=0)
            fails.append(f"frame {i}: empty")
        else:
            row["height"] = body_height(f)
            row["bottom"] = bb[3]
            row["count"] = int((a == 255).sum())
            row["centre"] = [round(c, 2) for c in centre(f)]
            row["palette"] = round(exact_palette_share(f, master), 4)
            if not (lo <= row["height"] <= hi):
                fails.append(f"frame {i}: height {row['height']} outside {lo}..{hi}")
            if not row["alpha_ok"]:
                fails.append(f"frame {i}: alpha not 0/255")
            if row["palette"] < 1.0:
                fails.append(f"frame {i}: {100 * (1 - row['palette']):.1f}% of pixels outside the master palette")
        per.append(row)
    bottoms = [r["bottom"] for r in per if r["bottom"] >= 0]
    base_spread = (max(bottoms) - min(bottoms)) if bottoms else 0
    if ground and base_spread > BASELINE_TOL.get(kind, 0):
        fails.append(f"feet baseline moves by {base_spread} px (bottoms {bottoms})")
    hist = colour_hist(frames, master)
    hidle = colour_hist([idle], master)
    inter = float(np.minimum(hist, hidle).sum())
    if inter < HIST_FLOOR:
        fails.append(f"colour histogram intersection {inter:.2f} below {HIST_FLOOR}")
    max_count, max_centre = 0.0, 0.0
    pairs = list(zip(range(len(frames) - 1), range(1, len(frames))))
    if loop and len(frames) > 1:
        pairs.append((len(frames) - 1, 0))
    for a_i, b_i in pairs:
        ca, cb = per[a_i].get("count", 0), per[b_i].get("count", 0)
        if ca == 0 or cb == 0:
            continue
        dc = abs(cb - ca) / ca
        pa, pb = np.array(per[a_i]["centre"]), np.array(per[b_i]["centre"])
        dm = float(np.linalg.norm(pb - pa))
        max_count, max_centre = max(max_count, dc), max(max_centre, dm)
        if kind in ("idle", "run"):
            if dc > COUNT_JUMP:
                fails.append(f"frames {a_i}->{b_i}: pixel count jumps {100 * dc:.0f}% (limit 25%)")
            if dm > CENTRE_JUMP:
                fails.append(f"frames {a_i}->{b_i}: centre jumps {dm:.1f} px (limit 2)")
    summary = {"frames": len(frames), "kind": kind, "baseline_spread_px": base_spread,
               "hist_intersection": round(inter, 3), "max_count_jump": round(max_count, 3),
               "max_centre_jump_px": round(max_centre, 2),
               "heights": [r["height"] for r in per]}
    return {"pass": not fails, "fails": fails, "summary": summary, "per_frame": per}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("paths", nargs="+")
    ap.add_argument("--kind", default="attack", choices=sorted(HEIGHT_RULES))
    ap.add_argument("--loop", action="store_true")
    ap.add_argument("--json", default="")
    a = ap.parse_args()
    paths: list[Path] = []
    for p in a.paths:
        pp = Path(p)
        paths += sorted(pp.glob("*.png")) if pp.is_dir() else [pp]
    res = check_frames(pc.load_frames(paths), a.kind, loop=a.loop)
    print(json.dumps(res["summary"]))
    for f in res["fails"]:
        print("FAIL", f)
    print("PASS" if res["pass"] else "REJECT")
    if a.json:
        Path(a.json).write_text(json.dumps(res, indent=1), encoding="utf-8")
    return 0 if res["pass"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
