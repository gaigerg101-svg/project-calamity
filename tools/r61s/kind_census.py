#!/usr/bin/env python3
"""Run 61 lane S (N10): which sound every enemy kind makes as a walk fights it (tools/r61s/kind_census.gd; windowed, --nocap, the FS slot).

  python tools/r61s/kind_census.py --start=<JUMP TO beat> --secs=240 --name=<clip> [--dmg=1] [--f2.r61_sfx=on|off ...] [--timeout=400]
  python tools/r61s/kind_census.py --table=<dir>
Out: proofs/r61/s/kinds/<name>/kinds.json (events + sounds by tick) and table.md: kind x (tell, attack, hurt, die): how many times it happened,
how many had a sound within -2..+3 ticks, and which (layer:id). Layers: data = the kind's data json sound (SoundCues), r60 = Run 60's family
sound, r53 = the Snow / Wasteland bank (tells) or material hit layer (hit_*), r61 = this run's own sound. A hurt with only the r53 hit layer is
listed as "hit layer only" (a material click, no voice). Sound judged by meters only: this is the event log, not a listen.
"""
from __future__ import annotations

import json
import os
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r61")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r61s")
os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR61FS")
from godot_slot import run_godot  # noqa: E402

WHATS = ["tell", "attack", "hurt", "die"]


def _enemyish(s: dict, kind: str, what: str) -> bool:
    lay, sid = s["layer"], s["id"]
    if lay == "r61":
        return s.get("kind") == kind and s.get("what") == what
    if lay == "data":
        return sid.startswith("enemy_") or sid.startswith("boss_")
    if lay == "r60":
        return sid.startswith("enemy_") or sid.startswith("boss_")
    if lay == "r53":
        return not sid.startswith("foot") and not sid.startswith("step") and not sid.startswith("spot")
    return False


def table(out: Path) -> int:
    d = json.loads((out / "kinds.json").read_text(encoding="utf-8"))
    by_tick = defaultdict(list)
    for s in d["sounds"]:
        by_tick[int(s["tick"])].append(s)
    cells: dict = defaultdict(lambda: {"n": 0, "sounded": 0, "voice": 0, "src": defaultdict(int)})
    for e in d["events"]:
        kind, what, t = e["kind"], e["what"], int(e["tick"])
        c = cells[(kind, what)]
        c["n"] += 1
        hits = [s for k in range(t - 2, t + 4) for s in by_tick.get(k, []) if _enemyish(s, kind, what)]
        if hits:
            c["sounded"] += 1
            voice = [s for s in hits if not (s["layer"] == "r53" and s["id"].startswith("hit_"))]
            if voice or what != "hurt":
                c["voice"] += 1
            for s in hits:
                c["src"][f"{s['layer']}:{s['id']}"] += 1
    kinds = sorted({k for k, _ in cells})
    lines = [f"flags: r61_sfx {d.get('r61_sfx')}, r60_sfx {d.get('r60_sfx')}; {d.get('seconds')} s of walk. Cell = sounded / happened (sources). Sound judged by meters only.", "",
             "| kind | tell | attack | hurt | die |", "|---|---|---|---|---|"]
    silent = []
    for k in kinds:
        row = [k]
        for w in WHATS:
            c = cells.get((k, w))
            if c is None or c["n"] == 0:
                row.append("-")
                continue
            src = ", ".join(f"{s} x{n}" for s, n in sorted(c["src"].items(), key=lambda x: -x[1])[:3])
            flag = ""
            if c["sounded"] == 0:
                flag = " **SILENT**"
                silent.append(f"{k} {w}")
            elif w == "hurt" and c["voice"] == 0:
                flag = " **hit layer only**"
                silent.append(f"{k} {w} (hit layer only)")
            row.append(f"{c['sounded']}/{c['n']}{flag} ({src})")
        lines.append("| " + " | ".join(row) + " |")
    lines.append("")
    lines.append(f"N10 {'GREEN' if not silent else 'RED'}: silent cells {silent or 'none'}")
    (out / "table.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    return 0


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if "table" in args:
        return table(Path(args["table"]))
    start = args.get("start", "forest_edge")
    secs = float(args.get("secs", "240"))
    name = args.get("name", start)
    out = Path(args.get("out", str(ROOT / "proofs" / "r61" / "s" / "kinds" / name)))
    out.mkdir(parents=True, exist_ok=True)
    f2 = [f"--{k}={v}" for k, v in args.items() if k.startswith("f2.")]
    if not any(a.startswith("--f2.r61_sfx=") for a in f2):
        f2.append("--f2.r61_sfx=on")
    cmd = ["--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--path", str(ROOT), "--fixed-fps", "60", "res://tools/r61s/kind_census.tscn", "--",
           f"--start={start}", f"--max={secs + 10}", f"--dmg={args.get('dmg', '1')}", "--nocap", f"--secs={secs}", f"--out={out}"] + f2
    r = run_godot(cmd, timeout_s=int(args.get("timeout", "400")))
    (out / "godot.txt").write_text(r.stdout or "", encoding="utf-8", errors="replace")
    errs = [ln for ln in (r.stdout or "").splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
    print(f"walked {out} (godot exit {r.returncode}, timed out {r.timed_out}); SCRIPT ERRORs: {len(errs)}")
    for e in errs[:5]:
        print("  ", e[:200])
    if not (out / "kinds.json").exists():
        print("FAIL: no kinds.json")
        return 1
    table(out)
    return 0 if not errs else 2


if __name__ == "__main__":
    raise SystemExit(main())
