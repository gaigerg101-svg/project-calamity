#!/usr/bin/env python3
"""Run 48 lane F: THE CAMERA SHIVER PROBE (F2 CAMERA > R48 SETTLE, before / after).

  python tools/r48f/shiver_probe.py --settle=on|off [--start=desire_2] [--max=120] [--dmg=1]
  python tools/r48f/shiver_probe.py --read=<audit.jsonl>          # count an audit already written

One capture-free walk (tools/bots/walkthrough.py --nocap=1 --class=sword, real damage by default) with the per-tick audit on
(CALAMITY_R47_AUDIT=1: desire_visual.gd writes user://tests/r47_audit.jsonl, one line a tick), the row set by --f2.r48_settle. Then the
view's y is read per stage: a SHIVER is motion_audit's JITTER, +-1 px alternating 4+ ticks in a row; counted on `cb` (the camera's base y,
no shake) and on `cy` (the screen centre, the Run 47 audit's number, shake included). Prints shivers and shivers per minute per stage and
copies the audit to proofs/r48/f/shiver_<settle>_<start>.jsonl. Needs CALAMITY_RUN_DIR / CALAMITY_GODOT_SLOT / CALAMITY_USER_TAG like a lane.
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "r47f"))


def audit_path() -> Path:
    from godot_slot import USER_DIRS_ROOT  # noqa: E402
    tag = os.environ.get("CALAMITY_USER_TAG") or ROOT.name
    tag = "".join(c if c.isalnum() or c in "-_." else "_" for c in tag) or "default"
    return USER_DIRS_ROOT / tag / "Godot" / "app_userdata" / "Project Calamity (Demo 3)" / "tests" / "r47_audit.jsonl"


def shivers(vals: list[int]) -> int:
    """motion_audit.alternations' rule: 4+ consecutive 1 px steps, each the reverse of the one before."""
    d = [vals[k + 1] - vals[k] for k in range(len(vals) - 1)]
    n = 0
    k = 0
    while k < len(d) - 3:
        if all(abs(d[k + m]) == 1 for m in range(4)) and all(d[k + m] == -d[k + m + 1] for m in range(3)):
            e = k + 4
            while e < len(d) and abs(d[e]) == 1 and d[e] == -d[e - 1]:
                e += 1
            n += 1
            k = e
        else:
            k += 1
    return n


def count(path: Path) -> list[str]:
    by: dict[str, list[dict]] = {}
    with open(path, encoding="utf-8", errors="replace") as f:
        for ln in f:
            try:
                r = json.loads(ln)
            except ValueError:
                continue
            by.setdefault(str(r.get("st", "")), []).append(r)
    out = []
    for st, rows in by.items():
        if len(rows) < 120:
            continue
        mins = len(rows) / 3600.0
        cb = shivers([int(r.get("cb", 0)) for r in rows]) if "cb" in rows[0] else -1
        cy = shivers([int(round(float(r.get("cy", 0.0)))) for r in rows])
        out.append(f"{st or '-'}: {len(rows)} ticks ({len(rows) / 60.0:.1f} s): base-y shivers {cb} ({cb / mins:.1f}/min), "
                   f"screen-y shivers {cy} ({cy / mins:.1f}/min)")
    return out


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if "read" in args:
        print("\n".join(count(Path(args["read"]))))
        return 0
    settle = args.get("settle", "off")
    start = args.get("start", "desire_2")
    env = dict(os.environ)
    env["CALAMITY_R47_AUDIT"] = "1"
    ap = audit_path()
    if ap.exists():
        ap.unlink()
    cmd = [sys.executable, str(ROOT / "tools/bots/walkthrough.py"), f"--build=shiver_{settle}", f"--start={start}", "--class=sword", "--nocap=1",
           f"--timeout={int(args.get('max', '120')) + 120}", f"--dmg={args.get('dmg', '1')}", f"--max={args.get('max', '120')}", f"--f2.r48_settle={settle}"]
    r = subprocess.run(cmd, cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=int(args.get("max", "120")) + 300)
    tail = [ln for ln in r.stdout.splitlines() if ln.strip()][-3:]
    print("walk exit %d: %s" % (r.returncode, " | ".join(tail)))
    if not ap.exists():
        print(f"no audit at {ap}")
        return 1
    dst = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r48") / "f" / f"shiver_{settle}_{start}.jsonl"
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(ap, dst)
    print(f"settle {settle}, start {start}: audit {dst}")
    print("\n".join(count(dst)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
