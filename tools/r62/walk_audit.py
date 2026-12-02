#!/usr/bin/env python3
# Run 62 lead (from tools/r61/walk_audit.py): the run number moved to r62 (out dir proofs/r62/w, user folder calamity-demo-3-r62<lane>, slot CalamityGodotR62<Lane>).
# Run 61 lead (from tools/r60/walk_audit.py): the run number moved to r61 (out dir proofs/r61/w, user folder calamity-demo-3-r61<lane>, slot CalamityGodotR61<Lane>).
# Run 60 lead (from tools/r59/walk_audit.py): the run number moved to r60.
# Run 57 lead (from tools/r56/walk_audit.py): the run number moved to r57 (out dir proofs/r57/w, user folder calamity-demo-3-r57<lane>, slot CalamityGodotR57<Lane>; a worktree named ...-r57<lane> is that lane, main = Lead).
# Run 56 lead (from tools/r55/walk_audit.py): the run number moved to r56 (out dir proofs/r56/w, user folder calamity-demo-3-r56<lane>, slot CalamityGodotR56<Lane>; a worktree named ...-r56<lane> is that lane, main = Lead).
# Run 55 lead (from tools/r54/walk_audit.py): the run number moved to r55 (out dir proofs/r55/w, user folder calamity-demo-3-r55<lane>, slot CalamityGodotR55<Lane>; a worktree named ...-r55<lane> is that lane, main = Lead).
# Run 54 lead: tools/r53f/walk_audit.py with the out dir proofs/r54/w and the slot / user folder named after the worktree it runs in (main = Lead).
# Run 53 lead: a copy of tools/r52w/walk_audit.py for lane F (REDTEAM 8): out dir proofs/r53/w, r53 slot. --dmg= is passed through to the walk.
#!/usr/bin/env python3
"""Run 52 W: a beat walk with the per-tick room observer (tools/r52w/room_observer.gd). The lead's walkthrough, one extra node.

  python tools/r62/walk_audit.py --build=<b> --start=<beat> [--stop_at=<ctx prefix>] [--pics=<abs dir>: a picture every tick of each real join] [--begin_warm=1: what BEGIN's start does] [--f2.<row>=on|off ...] [--joins=<abs dir>] [--join_every=1] [--lean=1] [--max=280] [--timeout=300] [--class=sword] [--dmg=10]
  Beats: tools/ JUMP TO ids (data/test/jumps.json): forest_edge, sapheart, climb_out, snow_s1, snow_s3, snow_s4, snow_s6 ...; --stop_at= takes a walk context prefix
  (forest:boss, join:, snow:falls, snow:ridge, snow:mountain, snow:boss46, snow:join).
Output: proofs/r62/w/<build>_<hash>/ : walk_log.json, stills/ (--lean: a JPEG every 4 s), audit.jsonl (one line per event), audit.jsonl.summary.json, joins/ (with --joins).
Prints the observer's summary and the worst few events per kind. Exit 0 = the walk PASSed.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r62")
_LANE = ROOT.name.rsplit("-r62", 1)[1] if "-r62" in ROOT.name else "lead"
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r62" + _LANE)
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR62" + _LANE.capitalize())
from godot_slot import run_godot  # noqa: E402


def read_events(p: Path) -> list[dict]:
    rows: list[dict] = []
    if not p.exists():
        return rows
    for ln in p.read_text(encoding="utf-8", errors="replace").splitlines():
        try:
            r = json.loads(ln)
        except json.JSONDecodeError:
            continue
        if not isinstance(r.get("k"), str):  # the first build wrote the ink fade's k over the event kind
            r["ik"], r["k"] = r.get("k"), "ink"
        rows.append(r)
    return rows


def report(rows: list[dict]) -> list[str]:
    out: list[str] = []
    cnt = Counter(r["k"] for r in rows)
    out.append("events: " + ", ".join(f"{k} {n}" for k, n in sorted(cnt.items())))
    for r in rows:
        k = r["k"]
        if k == "spawn" and r.get("inside") and r.get("settled") and not r.get("entrance"):
            out.append(f"POP-IN spawn t={r['t']} {r['room']} {r['name']} {r['script']} at {r['pos']} (inside the view, no entrance, wake {r.get('wake_px')})")
        elif k == "chunk_in" and r.get("overlaps_view") and r.get("settled"):
            out.append(f"CHUNK-IN-VIEW t={r['t']} {r['room']} chunk {r['i']} x0 {r['x0']} view {r['view']} props {r.get('props_in_view')}")
        elif k == "camsnap":
            out.append(f"CAMSNAP t={r['t']} {r['room']} dcam {r['dcam']} dhero {r['dhero']} cam {r['cam']} ink {r.get('ink')}")
        elif k == "hitch":
            out.append(f"HITCH t={r['t']} {r['room']} {r['ms']} ms ink {r.get('ink')}")
        elif k == "solid":
            out.append(f"HERO IN SOLID t={r['t']} {r['room']} hero {r['hero']} {r['collider']}")
        elif k == "lock":
            out.append(f"LOCK t={r['t']} {r['room']} {r['entry']}")
        elif k == "stall":
            out.append(f"STALL t={r['t']} {r['room']} x {r['x']}")
        elif k == "ink_done":
            out.append(f"INK t={r['t']} {r['room']} {r['ticks']} ticks up, {r['wall_ms']} ms of wall time")
        elif k == "hurt":
            out.append(f"HURT t={r['t']} {r['room']} {r['dmg']} at {r['pos']} near {r['near']} hero {r['hero']}")
        elif k == "first_view" and r.get("state") in ("tell", "attack", "active", "strike", "windup"):
            out.append(f"FIRST-VIEW-ATTACKING t={r['t']} {r['room']} {r['name']} {r['state']} dist {r['dist_hero']}")
    return out


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    build = args.get("build", "local")
    head = subprocess.run(["git", "rev-parse", "--short=8", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    out = ROOT / "proofs" / "r62" / "w" / f"{build}_{head}"
    out.mkdir(parents=True, exist_ok=True)
    audit = out / "audit.jsonl"
    extra = [f"--out={out}", f"--max={args.get('max', '280')}", f"--start={args['start']}", f"--dmg={args.get('dmg', '10')}", f"--audit_out={audit}",
             f"--class={args.get('class', 'sword')}"]
    for k in ("stop_at", "joins", "join_every", "strips", "still_ticks"):
        if args.get(k):
            extra.append(f"--{k}={args[k]}")
    if args.get("pics"):
        extra.append(f"--audit_pics={args['pics']}")
    if args.get("begin_warm") == "1":
        extra.append("--begin_warm")
    extra += [a for a in sys.argv[1:] if a.startswith("--f2.")]  # --f2.r37_snow_pass=on --f2.r52_snow_rooms=on ... (a beat walk never registers the rows the title registers)
    if args.get("lean", "1") == "1":
        extra.append("--lean")
    if args.get("nocap") == "1":
        extra.append("--nocap")
    cmd = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--fixed-fps", "60", "res://tools/r52w/walk_audit.tscn", "--"] + extra
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "300")))
    (out / "walk_stdout.txt").write_text(r.stdout[-200000:], encoding="utf-8")
    lines = [ln for ln in r.stdout.splitlines() if ln.startswith("WALK") or "SCRIPT ERROR" in ln]
    print("\n".join(lines[-40:]))
    rows = read_events(audit)
    rep = report(rows)
    (out / "audit_report.txt").write_text("\n".join(rep) + "\n", encoding="utf-8")
    print("\n".join(rep[:120]))
    lg = out / "walk_log.json"
    ok = False
    if lg.exists():
        d = json.loads(lg.read_text(encoding="utf-8"))
        print(f"WALK {d.get('result')} in {d.get('seconds')} s; fails: {d.get('fails')}")
        ok = d.get("result") == "PASS"
    else:
        print("no walk_log.json: timed out or crashed (returncode %s)" % r.returncode)
    print(f"out: {out}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
