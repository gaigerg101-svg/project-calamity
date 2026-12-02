#!/usr/bin/env python3
"""pops: lists every body pop in the pop_probe rows (Run 10 lane A, item 1 "choppy").

    python -I tools/pixellab/pops/pops.py proofs/r10/a/pops/before [--json=out.json] [--quiet]

A pop = the composite body's centroid (hero-local, facing right) moves more than 6 px from one tick to the next.
Also listed: the run cycle restarting or skipping (a run drawing that is not the same or the next one), and the head's sideways
shake against the hero (head x in the world minus the hero's own move, per tick; the foot lock's sawtooth shows here).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

POP = 6.0


def dface(r: dict) -> int:
    """The facing the body is DRAWN with (a skid keeps the old side while the hero already faces the new one)."""
    lay = r.get("layers") or []
    return -1 if lay and str(lay[-1]).endswith("F") else 1


def analyse(d: dict) -> dict:
    rows = d["rows"]
    pops = []
    skips = []
    shake = []
    for a, b in zip(rows, rows[1:]):
        if not a["n"] or not b["n"]:
            continue
        dx, dy = dface(b) * b["cx"] - dface(a) * a["cx"], b["cy"] - a["cy"]  # in the world (a turn flips the drawing), hero motion taken out
        dist = math.hypot(dx, dy)
        if dist > POP:
            pops.append({"f": b["f"], "from": f"{a['anim']}:{a['fr']}", "to": f"{b['anim']}:{b['fr']}", "d": round(dist, 1), "dx": round(dx, 1), "dy": round(dy, 1),
                         "st": f"{a['st']}->{b['st']}", "vx": b["vx"],
                         "head": round(math.hypot(b["hx"] - a["hx"], b["top"] - a["top"]), 1)})
        if a["anim"] == "run" and b["anim"] == "run" and b["fr"] not in (a["fr"], (a["fr"] + 1) % 8):
            skips.append({"f": b["f"], "from": a["fr"], "to": b["fr"]})
        if a["face"] == b["face"]:
            hw_a = a["x"] + a["face"] * a["hx"]
            hw_b = b["x"] + b["face"] * b["hx"]
            shake.append(abs((hw_b - hw_a) - (b["x"] - a["x"])))
    slide = []  # an attack drawing held over two ticks on the floor: how far its lowest boot row moved in the world
    for a, b in zip(rows, rows[1:]):
        if a["st"] == "attack" and b["st"] == "attack" and a["fl"] and b["fl"] and a["anim"] == b["anim"] and a["fr"] == b["fr"] and "bx" in a and a["face"] == b["face"]:
            slide.append(abs((b["x"] + b["face"] * b["bx"]) - (a["x"] + a["face"] * a["bx"])))
    entries = []
    for a, b in zip(rows, rows[1:]):
        if b["anim"] != a["anim"]:
            entries.append(f"{b['f']}:{a['anim']}:{a['fr']}>{b['anim']}:{b['fr']}")
    return {"name": d["name"], "ticks": len(rows), "pops": pops, "run_skips": skips,
            "head_shake_mean": round(sum(shake) / max(len(shake), 1), 2), "head_shake_max": round(max(shake) if shake else 0.0, 1),
            "head_shake_over3": sum(1 for s in shake if s > 3.0), "changes": entries,
            "attack_slide_mean": round(sum(slide) / len(slide), 2) if slide else None, "attack_slide_max": round(max(slide), 1) if slide else None, "attack_slide_n": len(slide),
            "attack_clips": sorted({r["anim"] for r in rows if r["st"] == "attack"})}


def main() -> int:
    src = Path(sys.argv[1])
    quiet = "--quiet" in sys.argv
    out = None
    for a in sys.argv[2:]:
        if a.startswith("--json="):
            out = a.split("=", 1)[1]
    reps = [analyse(json.loads(p.read_text(encoding="utf-8"))) for p in sorted(src.glob("*.json")) if p.name != "summary.json"]
    total = 0
    for r in reps:
        total += len(r["pops"])
        if r["attack_slide_n"]:
            print(f"   attack drawings held on the floor: slide mean {r['attack_slide_mean']} px/tick, max {r['attack_slide_max']} ({r['attack_slide_n']} tick pairs) clips {r['attack_clips']}")
        print(f"== {r['name']}: {len(r['pops'])} pops, run skips {len(r['run_skips'])}, head shake mean {r['head_shake_mean']} max {r['head_shake_max']} (>3 px: {r['head_shake_over3']} ticks)")
        for p in r["pops"]:
            print(f"   f{p['f']:3d} {p['from']:>16} -> {p['to']:<16} {p['d']:5.1f} px (dx {p['dx']:+.1f} dy {p['dy']:+.1f}) {p['st']} vx {p['vx']} head {p['head']}")
        if not quiet:
            print("   changes:", " ".join(r["changes"]))
            if r["run_skips"]:
                print("   run skips:", r["run_skips"])
    print(f"TOTAL pops: {total}")
    if out:
        Path(out).write_text(json.dumps({"total": total, "scenarios": reps}, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
