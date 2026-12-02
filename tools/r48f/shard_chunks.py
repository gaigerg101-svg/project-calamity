#!/usr/bin/env python3
"""Run 48 lane F: a dry run of ONE gate shard's gdUnit share on this tree, in chunks that each fit a 10-minute foreground call.

  python tools/r48f/shard_chunks.py plan [--shard=1] [--chunk_s=420]     # the shard's suites (tools/r20/gate_shards.plan) split by known times
  python tools/r48f/shard_chunks.py run --chunk=K [--shard=1] [--chunk_s=420] [--timeout=570]

One headless Godot per chunk through tools/godot_slot.py, the gate's own gdUnit arguments (no --fixed-fps, as check.ps1), output streamed to
proofs/<run>/f/shard<S>_chunk<K>.log (never read whole: the summary is read line by line). Prints suites run / planned and the failed cases.
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "r20"))
sys.path.insert(0, str(ROOT / "tools"))
ANSI = re.compile(r"\x1b\[[0-9;]*m")


def chunks(shard: int, chunk_s: float, listed: str = "") -> list[list[str]]:
    import gate_shards  # noqa: E402
    times = gate_shards.known_times()
    import contextlib, io
    if listed:  # --list=<json>: an explicit suite list (shard 0 by convention)
        import json as _json
        suites = _json.loads(Path(listed).read_text(encoding="utf-8"))
    else:
        with contextlib.redirect_stdout(io.StringIO()):
            bins = gate_shards.plan(ROOT)
        suites = bins[shard - 1]
    out: list[list[str]] = []
    cur: list[str] = []
    acc = 0.0
    for s in suites:  # the plan's own order (longest first), so a chunk is what the shard would run next
        t = times.get(s, 20.0)
        if cur and acc + t > chunk_s:
            out.append(cur)
            cur, acc = [], 0.0
        cur.append(s)
        acc += t
    if cur:
        out.append(cur)
    return out


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    stop = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r48") / "f" / "STOP"
    if len(sys.argv) > 1 and sys.argv[1] == "run" and stop.exists():  # the lead's stop: no new Godot from a loop already started
        print(f"shard_chunks: {stop} exists: not starting chunk {args.get('chunk')}")
        return 0
    shard = int(args.get("shard", "1"))
    chunk_s = float(args.get("chunk_s", "420"))
    import json
    import gate_shards  # noqa: E402
    times = gate_shards.known_times()
    saved = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r48") / "f" / f"shard{shard}_plan.json"
    if len(sys.argv) > 1 and sys.argv[1] == "plan" or not saved.exists():  # the chunk list is fixed once (a merge mid-run must not reshuffle it)
        cs = chunks(shard, chunk_s, args.get("list", ""))
        saved.parent.mkdir(parents=True, exist_ok=True)
        saved.write_text(json.dumps(cs), encoding="utf-8")
    else:
        cs = json.loads(saved.read_text(encoding="utf-8"))
    if len(sys.argv) < 2 or sys.argv[1] == "plan":
        for k, c in enumerate(cs):
            print(f"chunk {k}: {len(c)} suites, ~{int(sum(times.get(s, 20.0) for s in c))} s: {', '.join(c[:6])}{' ...' if len(c) > 6 else ''}")
        print(f"shard {shard}: {sum(len(c) for c in cs)} suites in {len(cs)} chunks")
        return 0
    k = int(args["chunk"])
    suites = cs[k][int(args.get("skip", "0")):]  # --skip=N: the chunk's tail only (a chunk the timeout cut)
    if "half" in args:  # --half=0|1: one half of the chunk (a chunk too long for one 10-minute call)
        mid = len(suites) // 2
        suites = suites[:mid] if args["half"] == "0" else suites[mid:]
    out = ROOT / "proofs" / os.environ.get("CALAMITY_RUN_DIR", "r48") / "f" / f"shard{shard}_chunk{k}{args.get('tag', '')}.log"
    out.parent.mkdir(parents=True, exist_ok=True)
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", args.get("timeout", "570"), "--", "--headless", "--path", str(ROOT),
           "-s", "-d", "--remote-debug", "tcp://127.0.0.1:1", "res://addons/gdUnit4/bin/GdUnitCmdTool.gd"]
    for s in suites:
        cmd += ["-a", f"res://tests/{s}.gd"]
    cmd += ["--ignoreHeadlessMode", "-c"]
    with open(out, "w", encoding="utf-8", errors="replace") as f:
        rc = subprocess.run(cmd, cwd=ROOT, stdout=f, stderr=subprocess.STDOUT).returncode
    ran = 0
    fails: list[str] = []
    overall = ""
    errs = 0
    with open(out, encoding="utf-8", errors="replace") as f:
        for ln in f:
            ln = ANSI.sub("", ln)
            if "Run Test Suite:" in ln:
                ran += 1
            m = re.search(r"res://tests/(\S+)\.gd > (\S+) FAILED", ln)
            if m:
                fails.append(f"{m.group(1)}::{m.group(2)}")
            if "Overall Summary:" in ln:
                overall = ln.strip()
            if "SCRIPT ERROR" in ln:
                errs += 1
    print(f"shard {shard} chunk {k}: exit {rc}, {ran}/{len(suites)} suites, {len(fails)} failed cases, {errs} SCRIPT ERROR lines; {overall}; log {out}")
    for x in fails:
        print("  FAILED " + x)
    return 0 if rc in (0, 101) and not fails else 1


if __name__ == "__main__":
    raise SystemExit(main())
