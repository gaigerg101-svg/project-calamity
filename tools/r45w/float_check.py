#!/usr/bin/env python3
"""Run 45 W: the float check, every lane runs it before a head (docs/goal45/ITER_W.md row 2).

  python tools/r45w/float_check.py [--areas=forest,snow,wasteland] [--scene=res://rooms/snow/trail.tscn ...] [--step=320] [--census=1] [--timeout=240] [--baseline=1] [--write-baseline=1]
  --baseline=1   (what every lane's check runs) floats listed in tools/r45w/float_baseline.json are KNOWN (W is fixing them: listed, not RED); any float NOT in the file is RED.
  --write-baseline=1  rewrites that file from the floats found now. No flag = strict: every float is RED (the walks and the final).

Loads each room headless through godot_slot (its own user://), walks its chunk stream, and fails on an enemy or a registered prop whose lowest drawn row has no collider
within 2 px (stand / perch), a hanging thing with no anchor (or an anchor that floats), unless it is a free flyer (data `flies`, tools/r45w/float_rules.json). Writes
proofs/r45/w/float/<room>.json and prints ONE summary line:  FLOAT CHECK GREEN|RED: <n> rooms, <checked> bodies, <fails> floats, <warns> warnings.
Exit 0 = GREEN. A room that fails to load is RED (never silently skipped).
"""
from __future__ import annotations

import json
import os
import re
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

AREAS: dict[str, list[str]] = {
    "forest": ["res://rooms/forest/forest.tscn", "res://rooms/forest/deep.tscn", "res://rooms/forest/join_hall.tscn"],
    "snow": ["res://rooms/snow/trail.tscn", "res://rooms/snow/falls.tscn", "res://rooms/snow/ridge.tscn", "res://rooms/snow/mountain.tscn", "res://rooms/snow/join.tscn",
             "res://rooms/snow/boss46/arena46.tscn"],  # Run 46 R: the frozen shaft (its rings' chains, the boss on the slab)
    "wasteland": ["res://rooms/wasteland/place44.tscn"],  # the shipping Wasteland (Run 44: place44 ON; place41 / wasteland.tscn are the OFF side: --scene= them by hand)
}


BASELINE = ROOT / "tools" / "r45w" / "float_baseline.json"
KEY = re.compile(r"^(FLOAT .*? at \(-?\d+, -?\d+\))")


def key_of(scene: str, fail: str) -> str:
    m = KEY.match(fail)
    return scene + "|" + (m.group(1) if m else fail)


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    run = os.environ.setdefault("CALAMITY_RUN_DIR", "r45")
    os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodot" + run.upper() + "W")
    from godot_slot import run_godot  # noqa: E402

    scenes = [a[8:] for a in sys.argv[1:] if a.startswith("--scene=")]
    if not scenes:
        for area in args.get("areas", "forest,snow,wasteland").split(","):
            scenes += AREAS.get(area, [])
    out_dir = ROOT / "proofs" / "r45" / "w" / "float"
    out_dir.mkdir(parents=True, exist_ok=True)
    t0 = time.time()
    checked = fails = warns = 0
    lines: list[str] = []
    red = False
    use_base = args.get("baseline") == "1"
    known: set[str] = set(json.loads(BASELINE.read_text(encoding="utf-8")).get("known", [])) if (use_base and BASELINE.exists()) else set()
    found: list[str] = []
    n_known = 0
    for sc in scenes:
        name = sc.rsplit("/", 2)[-2] + "_" + sc.rsplit("/", 1)[-1].replace(".tscn", "")
        out = out_dir / f"{name}.json"
        if out.exists():
            out.unlink()
        r = run_godot(["--headless", "--path", str(ROOT), "res://tools/r45w/float_check.tscn", "--", f"--scene={sc}", f"--out={out}",
                       f"--step={args.get('step', '320')}", f"--census={args.get('census', '0')}"],
                      timeout_s=float(args.get("timeout", "240")))
        if not out.exists():
            red = True
            tail = (r.stdout or "")[-400:].replace("\n", " | ")
            lines.append(f"  RED {sc}: no result (rc {r.returncode}{', TIMEOUT' if getattr(r, 'timed_out', False) else ''}) {tail}")
            continue
        d = json.loads(out.read_text(encoding="utf-8"))
        checked += int(d["checked"])
        warns += len(d["warns"])
        new_fails = []
        for f in d["fails"]:
            k = key_of(sc, f)
            found.append(k)
            if k in known:
                n_known += 1
            else:
                new_fails.append(f)
        fails += len(new_fails)
        lines.append(f"  {sc}: {d['stops']} stops, {d['checked']} bodies, {len(new_fails)} floats ({len(d['fails']) - len(new_fails)} known), {len(d['warns'])} warnings")
        for f in new_fails:
            lines.append("    " + f)
        for w in d["warns"][:6]:
            lines.append("    warn: " + w)
    if args.get("write-baseline") == "1":
        BASELINE.write_text(json.dumps({"_about": "Run 45 W: floats that exist in v3-r44-final and are being fixed; float_check.py --baseline=1 lists them as known. It shrinks to [] by the final (the walks run strict).", "known": sorted(set(found))}, indent=1) + "\n", encoding="utf-8")
        lines.append(f"  wrote {BASELINE.name}: {len(set(found))} known floats")
    red = red or fails > 0
    print("\n".join(lines))
    print(f"FLOAT CHECK {'RED' if red else 'GREEN'}: {len(scenes)} rooms, {checked} bodies, {fails} floats, {n_known} known (baseline), {warns} warnings, {time.time() - t0:.0f} s")
    return 1 if red else 0


if __name__ == "__main__":
    sys.exit(main())
