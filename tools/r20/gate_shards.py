#!/usr/bin/env python3
"""Run 20: the full gate in 3 shards that run in parallel, each in its own worktree, Godot slot and user:// folder.

  python tools/r20/gate_shards.py plan                 # print the shard plan (suites balanced by last known times)
  python tools/r20/gate_shards.py run [--commit=HEAD] [--timeout=3600] [--only=2,3] [--limit=N: dry run, N short suites per shard] [--no-window: skip shard 1's real-mouse checks]
                                                        # check out <commit> in ../calamity-demo-3-ci, -ci2, -ci3 (detached),
                                                        # run check.ps1 -ShardIndex i -ShardCount 3 in each at once, merge results
  python tools/r20/gate_shards.py summary [--only=2,3]  # rebuild gate_summary.md from the logs already in the out dir (no Godot)
Output: docs/reports/$CALAMITY_GATE_DIR (default run21)/gate_shard<i>.log + gate_shard<i>_gdunit.log + gate_summary.md.
Exit 0 = every shard that ran is ALL GREEN.

Shard 1 also runs the non-gdUnit steps (scripts, lints, tool tests, gg_locks, the window check); shards 2-3 run import + their
gdUnit share only. Suite times come from the newest gdUnit logs we have (docs/reports/run19/gdunit_final.log, any
docs/reports/run2*/gate_shard*.log); an unknown suite counts 20 s. The plan is written to .godot/gate_shards.json in each
worktree (check.ps1 reads it).

Run 48 (REDTEAM 4): --only=2,3 runs only those shards (1-based, the same numbers as check.ps1 -ShardIndex; the plan still
splits the suites three ways, so shard 2 runs exactly shard 2's share); the default --timeout is 3600 s (Run 47's shards took
51-54 min, 1800 killed them); every log is read LINE BY LINE (a 2.76 GB gdUnit log was read whole in Run 47); --no-window only
matters for shard 1 (shards 2-3 never open a window). Each shard's user:// tag is set to its worktree's name (CALAMITY_USER_TAG),
its old Godot user logs (calamity-userdirs/<tag>/Godot/app_userdata/*/logs/*.log) are removed before the run and a log over 256 MB
is cut to its last 16 MB after it (the lead: -ci2 held 4.8 GB of old flood logs).
"""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path
from typing import Iterator

ROOT = Path(__file__).resolve().parents[2]
PARENT = ROOT.parent
SHARDS = 3
WT = [PARENT / "calamity-demo-3-ci", PARENT / "calamity-demo-3-ci2", PARENT / "calamity-demo-3-ci3"]
DEFAULT_TIMEOUT = 3600
ANSI = re.compile(r"\x1b\[[0-9;]*m")
SUITE_RE = re.compile(r"Run Test Suite: res://tests/(\S+)\.gd")
FAIL_RE = re.compile(r"res://tests/(\S+)\.gd > (\S+) FAILED")


def _secs(t: str) -> float:
    s = 0.0
    for num, unit in re.findall(r"([0-9.]+)\s*(min|ms|s)", t):
        v = float(num)
        s += v * 60 if unit == "min" else (v / 1000 if unit == "ms" else v)
    return s


def iter_lines(path: Path) -> Iterator[str]:
    """One log line at a time, ANSI colours stripped (never the whole file in memory)."""
    with open(path, encoding="utf-8", errors="replace") as f:
        for ln in f:
            yield ANSI.sub("", ln.rstrip("\r\n"))


def known_times() -> dict[str, float]:
    times: dict[str, float] = {}
    logs = [ROOT / "docs" / "reports" / "run19" / "gdunit_final.log"] + sorted((ROOT / "docs" / "reports").glob("run2*/gate_shard*.log"))
    for lg in logs:
        if not lg.exists():
            continue
        cur = ""
        for ln in iter_lines(lg):
            ln = ln.strip()
            m = SUITE_RE.search(ln)
            if m:
                cur = m.group(1)
            elif ln.startswith("Statistics:") and cur:
                times[cur] = _secs(ln.split("|")[-1])
                cur = ""
    return times


def plan(root: Path = ROOT) -> list[list[str]]:
    times = known_times()
    suites = sorted(p.stem for p in (root / "tests").glob("*_test.gd"))
    order = sorted(suites, key=lambda s: -times.get(s, 20.0))
    bins: list[list[str]] = [[] for _ in range(SHARDS)]
    load = [0.0] * SHARDS
    load[0] = 240.0  # shard 1 also runs the scripts/lint/tool tests/window steps
    for s in order:
        i = load.index(min(load))
        bins[i].append(s)
        load[i] += times.get(s, 20.0)
    if "r48_a_lying_test" in bins[0]:  # Run 50 lead: red only inside shard 1 (Runs 48-49; passes alone and beside its 4 neighbours in one process): run it in shard 2
        bins[0].remove("r48_a_lying_test"); bins[1].append("r48_a_lying_test")
    for i in range(SHARDS):
        print(f"shard {i + 1}: {len(bins[i])} suites, ~{int(load[i])} s")
    return bins


def parse_only(spec: str) -> list[int]:
    """'2,3' -> [2, 3] (1-based shard numbers, as check.ps1 -ShardIndex); '' -> every shard."""
    if not spec.strip():
        return list(range(1, SHARDS + 1))
    out: list[int] = []
    for part in spec.split(","):
        part = part.strip()
        if not part:
            continue
        n = int(part)
        if n < 1 or n > SHARDS:
            raise SystemExit(f"gate_shards: --only takes shard numbers 1..{SHARDS} (1-based, as check.ps1 -ShardIndex); got {n}")
        if n not in out:
            out.append(n)
    if not out:
        raise SystemExit("gate_shards: --only named no shard")
    return sorted(out)


def git(*a: str, cwd: Path = ROOT) -> str:
    return subprocess.run(["git", *a], cwd=cwd, capture_output=True, text=True).stdout.strip()


def prepare(commit: str, shards: list[int]) -> None:
    for n in shards:
        w = WT[n - 1]
        if not (w / ".git").exists():
            git("worktree", "add", "--detach", str(w), commit)
        else:
            git("-C", str(w), "checkout", "--detach", "-f", commit)
            git("-C", str(w), "clean", "-fdq", "tests", "game", "tools")
        src = ROOT / ".godot"
        if src.exists():
            subprocess.run(["robocopy", str(src), str(w / ".godot"), "/E", "/XD", "check_logs", "/NFL", "/NDL", "/NJH", "/NJS", "/NP"], capture_output=True)


USER_DIRS_ROOT = Path(os.environ.get("CALAMITY_USER_DIRS", r"C:\Users\gaige\calamity-userdirs"))  # the same root as tools/godot_slot.py
LOG_CAP = 256 * 1024 * 1024  # a shard's own Godot user log above this is cut to its last LOG_KEEP bytes after the run
LOG_KEEP = 16 * 1024 * 1024


def shard_tag(n: int) -> str:
    """Shard n's user:// tag = its worktree's name (set explicitly: a CALAMITY_USER_TAG left in the caller's shell must not
    put three shards in one user folder)."""
    return "".join(c if c.isalnum() or c in "-_." else "_" for c in WT[n - 1].name)


def shard_user_logs(n: int) -> list[Path]:
    """Godot's own file logs in shard n's isolated user folder (godot_slot sets APPDATA = calamity-userdirs/<tag>). Never GG's folder."""
    home = USER_DIRS_ROOT / shard_tag(n)
    if not home.exists():
        return []
    return sorted(home.glob("Godot/app_userdata/*/logs/*.log"))


def rotate_user_logs(shards: list[int]) -> int:
    """Run 48 (the lead, 24 Nov: -ci2's user folder held 4.8 GB of old flood logs): before a run, the shard's old Godot user logs go
    (Godot keeps 5 of them; check_logs/gdunit.log has the same output). Returns the bytes freed."""
    freed = 0
    for n in shards:
        for lg in shard_user_logs(n):
            try:
                sz = lg.stat().st_size
                lg.unlink()
                freed += sz
            except OSError:
                pass  # a log held open by a stray Godot: left alone
    return freed


def cap_user_logs(shards: list[int]) -> list[str]:
    """After a run: a shard's Godot user log over LOG_CAP keeps only its last LOG_KEEP bytes (the end, where a crash is)."""
    notes: list[str] = []
    for n in shards:
        for lg in shard_user_logs(n):
            try:
                sz = lg.stat().st_size
                if sz <= LOG_CAP:
                    continue
                with open(lg, "rb") as f:
                    f.seek(sz - LOG_KEEP)
                    tail = f.read()
                with open(lg, "wb") as f:
                    f.write(b"[gate_shards: cut from %d bytes to the last %d]\n" % (sz, len(tail)))
                    f.write(tail)
                notes.append(f"shard {n}: {lg.name} was {sz // (1024 * 1024)} MB, cut to the last {LOG_KEEP // (1024 * 1024)} MB")
            except OSError as e:
                notes.append(f"shard {n}: could not cap {lg.name}: {e}")
    return notes


def out_dir() -> Path:
    return ROOT / "docs" / "reports" / os.environ.get("CALAMITY_GATE_DIR", "run21")  # Run 21: never overwrite Run 20's record


def gdunit_stats(path: Path) -> tuple[int, list[str], str]:
    """(suites that started, failed 'suite::case', the last 'Overall Summary' line) read line by line."""
    ran = 0
    fails: list[str] = []
    overall = ""
    if not path.exists():
        return 0, [], ""
    for ln in iter_lines(path):
        if "Run Test Suite:" in ln:
            ran += 1
        if " FAILED" in ln:
            m = FAIL_RE.search(ln)
            if m:
                fails.append(f"{m.group(1)}::{m.group(2)}")
        if "Overall Summary:" in ln:
            overall = ln.strip()
    return ran, fails, overall


def last_check_line(path: Path) -> str:
    last = ""
    if path.exists():
        for ln in iter_lines(path):
            if ln.startswith("check.ps1:"):
                last = ln
    return last


def summarize(out: Path, shards: list[int], bins: list[list[str]] | None, codes: dict[int, int], sha: str, wall: int) -> list[str]:
    head = f"# Sharded full gate on {sha[:8]} ({time.strftime('%H:%M')}, {wall} s wall)" if sha else f"# Sharded full gate summary ({time.strftime('%H:%M')})"
    lines = [head, ""]
    if shards != list(range(1, SHARDS + 1)):
        skipped = [n for n in range(1, SHARDS + 1) if n not in shards]
        lines += [f"Only shard(s) {', '.join(map(str, shards))} ran (--only); shard(s) {', '.join(map(str, skipped))} NOT run"
                  + (" (shard 1 = the lints, tool tests, window checks and its gdUnit share)" if 1 in skipped else "") + ".", ""]
    allfail: list[str] = []
    for n in shards:
        ran, fails, overall = gdunit_stats(out / f"gate_shard{n}_gdunit.log")
        allfail += fails
        planned = f"/{len(bins[n - 1])}" if bins else ""
        last = last_check_line(out / f"gate_shard{n}.log")
        code = codes.get(n)
        lines.append(f"- shard {n}: exit {code if code is not None else '?'}, {ran}{planned} suites ran, {len(fails)} failed cases; "
                     f"{last if last else 'no summary'}{'; ' + overall if overall else ''}")
    lines += (["", "## Failed cases"] + [f"- {f}" for f in allfail]) if allfail else ["", "No failed cases."]
    (out / "gate_summary.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return lines


def run(commit: str, timeout: int, limit: int = 0, no_window: bool = False, only: str = "") -> int:
    shards = parse_only(only)
    sha = git("rev-parse", commit)
    prepare(sha, shards)
    bins = plan(WT[shards[0] - 1])
    if limit > 0:  # a dry run of the machinery: the first <limit> (shortest) suites per shard
        tm = known_times()
        bins = [sorted(b, key=lambda x: tm.get(x, 20.0))[:limit] for b in bins]
    out = out_dir()
    out.mkdir(parents=True, exist_ok=True)
    freed = rotate_user_logs(shards)
    print(f"gate_shards: commit {sha[:8]}, shards {shards}, timeout {timeout} s, out {out}; old Godot user logs removed: {freed // (1024 * 1024)} MB", flush=True)
    procs: dict[int, tuple[subprocess.Popen, object]] = {}
    t0 = time.time()
    for n in shards:
        w = WT[n - 1]
        (w / ".godot").mkdir(exist_ok=True)
        (w / ".godot" / "gate_shards.json").write_text(json.dumps({"index": n, "count": SHARDS, "suites": bins[n - 1]}), encoding="utf-8")
        env = dict(os.environ)
        env["CALAMITY_GODOT_SLOT"] = f"Local\\CalamityGodotGateShard{n}"
        env["CALAMITY_USER_TAG"] = shard_tag(n)  # Run 48: each shard keeps its own -ci* user folder whatever the caller's shell sets
        log = open(out / f"gate_shard{n}.log", "w", encoding="utf-8")
        cmd = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(w / "tools" / "check.ps1"),
               "-ShardIndex", str(n), "-ShardCount", str(SHARDS), "-GdunitTimeout", str(timeout)] + (["-NoWindow"] if no_window else [])
        procs[n] = (subprocess.Popen(cmd, cwd=w, stdout=log, stderr=subprocess.STDOUT, env=env), log)
    codes: dict[int, int] = {}
    for n, (p, log) in procs.items():
        codes[n] = p.wait()
        log.close()  # type: ignore[attr-defined]
    # gdUnit's own log per shard (the full statistics); copied in chunks, never read whole
    for n in shards:
        g = WT[n - 1] / ".godot" / "check_logs" / "gdunit.log"
        if g.exists():
            shutil.copyfile(g, out / f"gate_shard{n}_gdunit.log")
    caps = cap_user_logs(shards)
    lines = summarize(out, shards, bins, codes, sha, int(time.time() - t0))
    if caps:
        lines += ["", "## Godot user logs capped"] + [f"- {c}" for c in caps]
        (out / "gate_summary.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    return 0 if all(c == 0 for c in codes.values()) else 1


if __name__ == "__main__":
    args = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    if len(sys.argv) > 1 and sys.argv[1] == "run":
        raise SystemExit(run(args.get("commit", "HEAD"), int(args.get("timeout", str(DEFAULT_TIMEOUT))), int(args.get("limit", "0")),
                             "--no-window" in sys.argv, args.get("only", "")))
    if len(sys.argv) > 1 and sys.argv[1] == "summary":
        _lines = summarize(out_dir(), parse_only(args.get("only", "")), None, {}, "", 0)
        print("\n".join(_lines))
        raise SystemExit(0)
    plan()
