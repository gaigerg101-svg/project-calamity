#!/usr/bin/env python3
"""Run 35 lane U, item 7: turns any number of playtest logs (game/test/playtest_log.gd: user://playtest/<date_time>.json) into one table.

  python tools/playtest_report.py <log.json | folder> [more ...] [--out report.md]

A folder is searched for *.json (recursively). Prints markdown: how many sessions and minutes, the weapons picked, minutes per beat (sessions, median, max), deaths per room and beat with the
top killers, stuck spots (a place he stood > 10 s: room, beat, x and y rounded to 50 px, how many times, the longest), and where sessions ended. A file that is not a playtest log is skipped
and counted. Reads only the paths given: never a default folder (GG's save folder is not touched).
"""
from __future__ import annotations

import argparse
import json
import statistics
import sys
from collections import Counter, defaultdict
from pathlib import Path


def load(paths: list[str]) -> tuple[list[dict], int]:
    logs: list[dict] = []
    skipped = 0
    files: list[Path] = []
    for p in paths:
        pp = Path(p)
        if pp.is_dir():
            files += sorted(pp.rglob("*.json"))
        elif pp.is_file():
            files.append(pp)
    for f in files:
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            skipped += 1
            continue
        if isinstance(d, dict) and d.get("version") == 1 and "beats" in d and "deaths" in d:
            d["_file"] = f.name
            logs.append(d)
        else:
            skipped += 1
    return logs, skipped


def rnd(v: float, step: int = 50) -> int:
    return int(round(float(v) / step) * step)


def table(head: list[str], rows: list[list]) -> list[str]:
    out = ["| " + " | ".join(head) + " |", "|" + "|".join("---" for _ in head) + "|"]
    for r in rows:
        out.append("| " + " | ".join(str(c) for c in r) + " |")
    return out


def report(logs: list[dict], skipped: int) -> str:
    lines: list[str] = ["# Playtest report", ""]
    total_s = sum(float(d.get("play_seconds", 0.0)) for d in logs)
    lines.append(f"{len(logs)} session(s), {total_s / 60.0:.1f} minutes of play" + (f" ({skipped} file(s) skipped: not playtest logs)" if skipped else ""))
    lines.append("")
    weapons = Counter(str(d.get("weapon", "?")) for d in logs)
    lines += ["## Weapon picked", ""] + table(["weapon", "sessions"], [[w, n] for w, n in weapons.most_common()]) + [""]
    per_beat: dict[str, list[float]] = defaultdict(list)
    for d in logs:
        for b in d.get("beats", []):
            per_beat[str(b.get("id", "?"))].append(float(b.get("minutes", 0.0)))
    rows = [[b, len(v), f"{statistics.median(v):.2f}", f"{max(v):.2f}"] for b, v in sorted(per_beat.items(), key=lambda kv: -sum(kv[1]))]
    lines += ["## Minutes per beat", ""] + table(["beat", "sessions", "median min", "max min"], rows) + [""]
    deaths: dict[tuple[str, str], list[str]] = defaultdict(list)
    for d in logs:
        for x in d.get("deaths", []):
            deaths[(str(x.get("room", "?")), str(x.get("beat", "?")))].append(str(x.get("killer", "unknown")))
    rows = [[room, beat, len(k), ", ".join(f"{n} x{c}" for n, c in Counter(k).most_common(3))] for (room, beat), k in sorted(deaths.items(), key=lambda kv: -len(kv[1]))]
    lines += ["## Deaths per room", ""] + (table(["room", "beat", "deaths", "top killers"], rows) if rows else ["No deaths."]) + [""]
    stuck: dict[tuple[str, str, int, int], list[float]] = defaultdict(list)
    for d in logs:
        for s in d.get("stills", []):
            stuck[(str(s.get("room", "?")), str(s.get("beat", "?")), rnd(s.get("x", 0)), rnd(s.get("y", 0)))].append(float(s.get("seconds", 0.0)))
    rows = [[room, beat, f"x {x}, y {y}", len(v), f"{max(v):.0f} s"] for (room, beat, x, y), v in sorted(stuck.items(), key=lambda kv: -len(kv[1]))]
    lines += ["## Stuck spots (standing still > 10 s)", ""] + (table(["room", "beat", "place", "times", "longest"], rows) if rows else ["No stuck spots."]) + [""]
    ends = Counter((str((d.get("end") or {}).get("room", "?")), str((d.get("end") or {}).get("beat", "?"))) for d in logs)
    lines += ["## Where sessions ended", ""] + table(["room", "beat", "sessions"], [[r, b, n] for (r, b), n in ends.most_common()])
    return "\n".join(lines) + "\n"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("paths", nargs="+")
    ap.add_argument("--out", default="")
    a = ap.parse_args()
    logs, skipped = load(a.paths)
    if not logs:
        print("no playtest logs found in", a.paths, file=sys.stderr)
        return 1
    md = report(logs, skipped)
    if a.out:
        Path(a.out).parent.mkdir(parents=True, exist_ok=True)
        Path(a.out).write_text(md, encoding="utf-8")
    sys.stdout.write(md)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
