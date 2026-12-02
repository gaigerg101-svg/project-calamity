"""Run 47 lane A: the AS-PLAYED number of the Hall from a census log (the game's own per-tick drawing log, --r47census), plus every hold > 12 ticks named.

  python tools/r47/hall_census.py <r47_census.jsonl> [--stage=chamber] [--skip=true_,idle] [--only=true_,set_amber] [--true] [--nohs] [--md=<file>]
--nohs drops the ticks F's census line flags "hs": 1 (hit-stop freezes) from the timeline before judging (the number is then about drawings, not about freezes).
Uses tools/r47lead/census.py's plays() / judge() (the lead's judge), restricted to one finale stage. Prints the stage's share passing, a table per id, and the
list of holds longer than 12 ticks: id, drawing index and name (r15 name or the extension's r47_<seg>_<k>), how long, at which second.
"""
from __future__ import annotations

import json
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47lead"))
import census as C  # noqa: E402


def main(argv: list[str]) -> int:
    args = [a for a in argv[1:] if not a.startswith("--")]
    o = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in argv[1:] if a.startswith("--"))  # a bare flag (--nohs, --true) = "1" (it was ignored before 19:50)
    stage = o.get("stage", "chamber")
    rows = []
    frozen: set[int] = set()
    for ln in Path(args[0]).read_text(encoding="utf-8").splitlines():
        ln = ln.strip()
        if ln.startswith("{"):
            try:
                d = json.loads(ln)
            except json.JSONDecodeError:
                continue
            if d.get("st") == stage:
                rows.append((int(d["t"]), str(d["id"]), int(d["i"])))
                if int(d.get("hs", 0)) == 1:
                    frozen.add(int(d["t"]))
    rows.sort()
    if "nohs" in o and frozen:
        # F's census line carries "hs": 1 on a tick where the actor was frozen (Actor.hitstop_f > 0): those ticks leave the timeline, a freeze is not a drawing held
        fs = sorted(frozen)
        import bisect
        rows = [(t - bisect.bisect_left(fs, t), pid, i) for t, pid, i in rows if t not in frozen]
    m15 = json.loads((ROOT / "assets/bosses/desire_r15/desire.json").read_text(encoding="utf-8-sig"))
    ext = ROOT / "assets/bosses/desire_r47/desire_r47.json"
    names = list(m15["frame_names"]) + (json.loads(ext.read_text(encoding="utf-8-sig"))["frame_names"] if ext.exists() else [])
    if "true" in o:  # Block B: the true form's names (desire_true + its extension) for the holds table
        mt = json.loads((ROOT / "assets/bosses/desire_true/desire.json").read_text(encoding="utf-8-sig"))
        ext_t = ROOT / "assets/bosses/desire_r47/true/desire_r47_true.json"
        names = list(mt["frame_names"]) + ([f["filename"] for f in json.loads(ext_t.read_text(encoding="utf-8-sig"))["frames"]] if ext_t.exists() else [])
    only = [x for x in o.get("only", "").split(",") if x]  # id prefixes kept (everything else left out)
    skip = [x for x in o.get("skip", "").split(",") if x]  # id prefixes left out (the Fall log idles in the true form's downed state for a minute: not the fight)
    ps = [(pid, t) for pid, t in C.plays(rows) if not any(pid.startswith(x) for x in skip) and (not only or any(pid.startswith(x) for x in only))]
    agg: dict[str, dict] = defaultdict(lambda: {"ticks": 0, "plays": 0, "pass": 0, "dps": [], "hold": 0})
    tot = ok_t = 0
    long_holds = []
    t = rows[0][0] if rows else 0
    for pid, ticks in ps:
        dps, hold, ok = C.judge(pid, ticks)
        a = agg[pid]
        a["ticks"] += len(ticks)
        a["plays"] += 1
        a["dps"].append((dps, len(ticks)))
        a["hold"] = max(a["hold"], hold)
        if ok:
            a["pass"] += len(ticks)
            ok_t += len(ticks)
        tot += len(ticks)
        run, start = 1, 0
        for k in range(1, len(ticks) + 1):
            if k < len(ticks) and ticks[k] == ticks[k - 1]:
                run += 1
                continue
            if run > 12:
                long_holds.append((run, pid, ticks[k - 1], round((t + start) / 60, 1)))
            run, start = 1, k
        t += len(ticks)
    lines = [f"## {stage}: AS PLAYED {100 * ok_t / max(tot, 1):.0f} % of {tot / 60:.1f} s pass ({len(ps)} plays, {len(agg)} ids)", "",
             "| id | kind | seconds | plays | drawings/s | longest hold | seconds passing | failing s |", "|---|---|---|---|---|---|---|---|"]
    for pid, a in sorted(agg.items(), key=lambda kv: -(kv[1]["ticks"] - kv[1]["pass"])):
        w = sum(n for _, n in a["dps"]) or 1
        lines.append(f"| {pid} | {'idle' if C.is_idle(pid) else 'motion'} | {a['ticks'] / 60:.1f} | {a['plays']} | {sum(d * n for d, n in a['dps']) / w:.1f} | {a['hold']} | {a['pass'] / 60:.1f} | {(a['ticks'] - a['pass']) / 60:.1f} |")
    lines += ["", f"Holds > 12 ticks ({len(long_holds)}):"]
    for run, pid, idx, sec in sorted(long_holds, reverse=True):
        lines.append(f"- {run:3d} ticks  {pid:22s} drawing #{idx} {names[idx] if 0 <= idx < len(names) else '?'}  at ~{sec} s of the stage log")
    text = "\n".join(lines) + "\n"
    print(text)
    if "md" in o:
        Path(o["md"]).write_text(text, encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
