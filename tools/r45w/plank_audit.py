#!/usr/bin/env python3
"""Run 45 W (GG 22 Nov: "planks without posts", "stone stacks on air"): which one-way planks of the Snow have NOTHING DRAWN under them.
Every chunk's `platforms` (one-way planks, chunk-local px) is read from rooms/snow/chunks/*.tscn and the chunk's painted play picture (art/arenas/snow/<scene>/play/<chunk>.png, RGBA, alpha 0 / 255, 640 wide,
world y room_top ..) is sampled under each plank END: the run of opaque pixels straight down from the plank's underside (a post, a stack, a cliff, the ground). A plank whose both ends have a run under MIN_RUN
px hangs on nothing (HANGS); one end only under MIN_RUN on a plank wider than LONG_W is a cantilever (CANT).
  python tools/r45w/plank_audit.py [--min=10] [--out=proofs/r45/w/plank_audit.json]
Writes the list as JSON: {"hangs": [{scene, chunk, world_x, world_y, w, left, right}], "cant": [...], "total": n}; game/world/snow/plank_posts.gd reads data/snow/plank_posts.json (a copy of the HANGS rows) and draws posts.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
AREAS = ["trail", "falls", "ridge", "mountain", "join"]
LONG_W = 90
PIER_MIN = 24  # a painted column under a plank end at least this tall is a pier
MAX_DENS = 0.04  # a plank with a painted Y gallows / strut / stack under it has >= 5% opaque pixels in the 40 rows under it; held by nothing: < 3%


def run_under(al: np.ndarray, x: int, y0: int, h: int) -> int:
    """Rows of opaque pixels straight down from y0 under column x (3 px wide, 2 of 3 opaque per row), a gap of one row allowed."""
    n, gap = 0, 0
    for y in range(max(0, y0), h):
        row = al[y, max(0, x - 1):x + 2]
        if int((row > 0).sum()) >= 2:
            n += 1 + gap
            gap = 0
        else:
            gap += 1
            if gap > 1:
                break
    return n


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    min_run = int(args.get("min", 10))
    hangs, cant, total = [], [], 0
    piers: list[dict] = []  # Run 45 W: painted piers / stacks under a plank end (a run >= PIER_MIN px): PlankPosts checks at runtime whether one ends in air and draws it down to the ground
    for scene in AREAS:
        jp = ROOT / "data" / "snow" / f"{scene}_r38.json"
        if not jp.exists():
            jp = ROOT / "data" / "snow" / f"{scene}.json"
        if not jp.exists():
            continue
        d = json.loads(jp.read_text(encoding="utf-8"))
        top = float(d.get("top", -360.0))
        for ch in d.get("chunks", []):
            cid = ch["id"]
            tscn = ROOT / ch["path"].replace("res://", "")
            pic = ROOT / "art" / "arenas" / "snow" / scene / "play" / f"{cid}.png"
            if not tscn.exists() or not pic.exists():
                continue
            txt = tscn.read_text(encoding="utf-8")
            m = re.search(r"platforms = Array\[Rect2\]\(\[(.*?)\]\)", txt)
            if not m:
                continue
            al = np.array(Image.open(pic).convert("RGBA"))[..., 3]
            hh = al.shape[0]
            for r in re.findall(r"Rect2\(([-0-9.]+), ([-0-9.]+), ([-0-9.]+), ([-0-9.]+)\)", m.group(1)):
                x, y, w, h = (float(v) for v in r)
                total += 1
                py = int(round(y - top)) + int(h)
                xl, xr = int(x + 5), int(x + w - 6)
                lft = run_under(al, xl, py, hh)
                rgt = run_under(al, xr, py, hh)
                band = al[py + 2:py + 42, max(0, int(x) + 4):min(640, int(x + w) - 4)]
                dens = float((band > 0).mean()) if band.size else 0.0
                row = {"scene": scene, "chunk": cid, "world_x": float(ch["x0"]) + x, "world_y": y, "w": w, "left": lft, "right": rgt, "dens": round(dens, 3)}
                for ex, run in ((xl, lft), (xr, rgt)):
                    if run >= PIER_MIN and scene != "falls":
                        brow = py + run  # the first row below the pier
                        pr_ = min(brow - 4, hh - 1)
                        a_, b_ = ex, ex
                        while a_ > 0 and al[pr_, a_ - 1] > 0 and ex - a_ < 40:
                            a_ -= 1
                        while b_ < 639 and al[pr_, b_ + 1] > 0 and b_ - ex < 40:
                            b_ += 1
                        if 6 <= b_ - a_ + 1 <= 40 and not any(p_["chunk"] == cid and p_["col"] == a_ and p_["row"] == brow for p_ in piers):
                            piers.append({"scene": scene, "chunk": cid, "col": a_, "row": brow, "x": float(ch["x0"]) + a_, "y": top + brow, "w": b_ - a_ + 1, "run": run})
                if lft < min_run and rgt < min_run and dens < MAX_DENS:
                    hangs.append(row)
                elif w >= LONG_W and (lft < min_run or rgt < min_run):
                    cant.append(row)
    out = {"min_run": min_run, "total": total, "hangs": hangs, "cant": cant}
    p = ROOT / args.get("out", "proofs/r45/w/plank_audit.json")
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(out, indent=1) + "\n", encoding="utf-8")
    if args.get("posts"):  # data/snow/plank_posts.json: the list PlankPosts reads (falls is left out: its chunks sit at a y offset)
        pp = ROOT / args["posts"]
        rows = [{"scene": h["scene"], "chunk": h["chunk"], "x": h["world_x"], "y": h["world_y"], "w": h["w"]} for h in hangs if h["scene"] != "falls"]
        pp.write_text(json.dumps({"_about": "Run 45 W: planks whose painted picture draws nothing under either end nor in the 40 rows under them (tools/r45w/plank_audit.py --posts=...): PlankPosts gives each a drawn support. world x / y = chunk x0 + the plank x, the plank y (room coordinates)", "planks": rows, "piers": [{"scene": p_["scene"], "chunk": p_["chunk"], "x": p_["x"], "y": p_["y"], "w": p_["w"], "col": p_["col"], "row": p_["row"]} for p_ in piers]}, indent=1) + "\n", encoding="utf-8")
    print(f"PLANK AUDIT: {total} planks, {len(hangs)} hang on nothing, {len(cant)} cantilevers (long, one end bare)")
    for r in hangs[:40]:
        print("  HANGS %-8s %-14s world (%6.0f, %5.0f) w %3.0f runs L%3d R%3d" % (r["scene"], r["chunk"], r["world_x"], r["world_y"], r["w"], r["left"], r["right"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
