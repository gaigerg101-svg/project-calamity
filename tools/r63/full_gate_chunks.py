#!/usr/bin/env python3
"""Run 63 lead's helper: the FULL gate's gdUnit suites in chunks of at most 25 suites a process (Run 62 lesson 2: three 246-suite shards
grew ~10 GB each and killed the machine), on TWO worktrees with their own Godot slots, one chunk per slot at a time. Resumable: every
finished chunk is a row in the table file and is skipped next time (unless --redo).

  python tools/r63/full_gate_chunks.py plan [--size=20]                       # print the chunks (no Godot)
  python tools/r63/full_gate_chunks.py run [--commit=HEAD] [--size=20] [--chunks=1,2] [--wt=ci3,r60s] [--timeout=1500] [--redo] [--no-import]
  python tools/r63/full_gate_chunks.py table [--commit=HEAD]                  # print the table so far (no Godot)

Worktrees: --wt names siblings of main (calamity-demo-3-<name>); default r60s only (the step-0 helper's tree). Every other worktree is a
lane's (-ci2 R, -ci3 S, ...) and -ci is wiped by the Stop hook (Run 56 lesson 2): a second tree is either a lane's tree once that lane has
handed in its last head and committed (the lead names it), or a new sparse one (git worktree add --detach ../calamity-demo-3-r63gate <sha>;
sparse '/*' '!/proofs/*'; its first import ~10 min). --wt=r60s,r60s runs two processes in one tree (Run 57 lesson 7: at most two).
Each worktree is checked out DETACHED at <commit> (refused when its git status shows tracked changes, or when a Godot process runs
with that worktree's path in its command line: a walk may be using it), imported once per commit (marker .godot/r63_gate_import_<sha8>),
then pulls chunks from one shared queue. Slots: Local\\CalamityGodotR63LM / ...LM2 (CALAMITY_GATE_SLOTS=a,b overrides; never R63L: lane S and the lead hold it; the
machine holds about 5 Godot processes: run the full gate with no builder alive). User folders: calamity-demo-3-r63gate-<wt>.
Every run is silent (--headless). GG's user folder is never touched (godot_slot isolates user://).
Output (in the worktree that runs this tool): proofs/r63/gate/<sha8>/table.tsv (chunk, verdict, suites, cases, errors, failures, seconds, worktree, first suite, last suite)
and chunk_NN.txt (the plain gdUnit output). A verdict is PASS only with a whole-run "Overall Summary" of 0 errors and 0 failures
(tools/r63/suites.py verdict()). Exit 0 = every chunk asked for is PASS.
Chunk order is alphabetical by suite name and the plan is written to plan.json beside the table, so a resume runs the same chunks
(a suite added after the plan is listed as NEW and run in an extra chunk).
"""
from __future__ import annotations

import json
import os
import queue
import re
import subprocess
import sys
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MAIN = ROOT.parent / "calamity-demo-3"
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "r63"))
MAX_SIZE = 25
ANSI = re.compile(r"\x1b\[[0-9;]*m")
COLS = ["chunk", "verdict", "suites", "cases", "errors", "failures", "seconds", "worktree", "first", "last", "when"]
_lock = threading.Lock()


def git(*a: str, cwd: Path = ROOT, check: bool = False) -> subprocess.CompletedProcess:
    r = subprocess.run(["git", *a], cwd=str(cwd), capture_output=True, text=True)
    if check and r.returncode != 0:
        raise SystemExit("git %s -> %d: %s" % (" ".join(a), r.returncode, (r.stderr or r.stdout).strip()[:300]))
    return r


def suites_at(sha: str) -> list[str]:
    out = git("ls-tree", "-r", "--name-only", sha, "--", "tests", check=True).stdout.split()
    return sorted(Path(p).stem for p in out if re.fullmatch(r"tests/[^/]+_test\.gd", p))


def make_plan(sha: str, size: int) -> list[list[str]]:
    s = suites_at(sha)
    return [s[i:i + size] for i in range(0, len(s), size)]


def out_dir(sha: str) -> Path:
    return ROOT / "proofs" / "r63" / "gate" / sha[:8]  # in the worktree that runs the tool (never main's folder while he plays)


def load_plan(sha: str, size: int) -> list[list[str]]:
    p = out_dir(sha) / "plan.json"
    if p.exists():
        chunks: list[list[str]] = json.loads(p.read_text(encoding="utf-8"))["chunks"]
        have = {s for c in chunks for s in c}
        new = [s for s in suites_at(sha) if s not in have]
        if new:
            print("NEW suites since the plan (an extra chunk):", new)
            chunks += [new[i:i + size] for i in range(0, len(new), size)]
        return chunks
    chunks = make_plan(sha, size)
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps({"sha": sha, "size": size, "chunks": chunks}, indent=1) + "\n", encoding="utf-8")
    return chunks


def read_table(sha: str) -> dict[int, dict[str, str]]:
    t = out_dir(sha) / "table.tsv"
    rows: dict[int, dict[str, str]] = {}
    if t.exists():
        for ln in t.read_text(encoding="utf-8").splitlines()[1:]:
            f = ln.split("\t")
            if len(f) == len(COLS):
                rows[int(f[0])] = dict(zip(COLS, f))
    return rows


def write_row(sha: str, row: dict[str, str]) -> None:
    with _lock:
        rows = read_table(sha)
        rows[int(row["chunk"])] = row
        t = out_dir(sha) / "table.tsv"
        t.write_text("\t".join(COLS) + "\n" + "".join("\t".join(str(rows[k][c]) for c in COLS) + "\n" for k in sorted(rows)), encoding="utf-8")


def godot_busy_in(wt: Path) -> list[str]:
    """PIDs of Godot processes whose command line names this worktree (a walk or a suite may be running there)."""
    ps = subprocess.run(["powershell", "-NoProfile", "-Command",
                         "Get-CimInstance Win32_Process -Filter \"Name like 'Godot%'\" | ForEach-Object { \"$($_.ProcessId)`t$($_.CommandLine)\" }"],
                        capture_output=True, text=True, timeout=60).stdout
    key = str(wt).replace("\\", "/").lower()
    return [ln.split("\t", 1)[0] for ln in ps.splitlines() if "\t" in ln and (key in ln.split("\t", 1)[1].replace("\\", "/").lower()
                                                                              or str(wt).lower() in ln.split("\t", 1)[1].lower())]


def prepare(wt: Path, sha: str, do_import: bool) -> None:
    if not (wt / ".git").exists():
        raise SystemExit(f"{wt} is not a worktree (make it first: git worktree add --detach {wt} {sha[:8]})")
    busy = godot_busy_in(wt)
    if busy:
        raise SystemExit(f"{wt.name}: a Godot process runs there now (PID {', '.join(busy)}): not touched")
    # A sparse builder tree has no proofs/: ten suites read res://proofs/... files (b5_fight_bot_test was red 2 errors + 1 failure on that
    # alone, 00:47): add every proofs folder a test names to the sparse set (subprocess, no Git Bash path rewrite: Run 23 lesson 1).
    if git("-C", str(wt), "sparse-checkout", "list").returncode == 0:
        need = sorted({"/" + m.rstrip("/").rsplit("/", 1)[0] + "/"  # the folder that holds the named file (or prefix)
                       for p in (wt / "tests").glob("*.gd") for m in re.findall(r"res://(proofs/[A-Za-z0-9_/.-]+)", p.read_text(encoding="utf-8", errors="replace"))})
        have = set(git("-C", str(wt), "sparse-checkout", "list").stdout.split())
        add = [d for d in need if d not in have]
        if add:
            r = git("-C", str(wt), "sparse-checkout", "add", *add)
            print(f"{wt.name}: sparse tree: added the test-read proofs folders {add} (exit {r.returncode})", flush=True)
    # proofs/ files a suite writes (move_runner_test rewrites proofs/n1/motion_check/mirror_log.json) are not a tree change that matters here
    if [ln for ln in git("-C", str(wt), "status", "--porcelain", "--untracked-files=no").stdout.splitlines() if ln.strip() and not ln[3:].startswith("proofs/")]:
        raise SystemExit(f"{wt.name}: tracked changes: commit or name them first (never stash)")
    if git("-C", str(wt), "rev-parse", "HEAD").stdout.strip() != sha:
        r = git("-C", str(wt), "checkout", "--detach", sha)
        if r.returncode != 0:
            raise SystemExit(f"{wt.name}: checkout {sha[:8]} failed: {(r.stderr or r.stdout).strip()[:300]}")
    mark = wt / ".godot" / f"r63_gate_import_{sha[:8]}"
    if do_import and not mark.exists():
        env = env_for(wt, slot_for(wt))
        t0 = time.time()
        r = subprocess.run([sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", "900", "--", "--headless", "--audio-driver", "Dummy",
                            "--path", str(wt), "--import"], capture_output=True, text=True, env=env, cwd=str(wt))
        errs = [ln for ln in (r.stdout + r.stderr).splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
        print(f"{wt.name}: import exit {r.returncode}, {len(errs)} script errors, {int(time.time() - t0)} s", flush=True)
        if errs:
            raise SystemExit(f"{wt.name}: import has script errors: " + " | ".join(e.strip()[:160] for e in errs[:5]))
        (wt / ".godot").mkdir(exist_ok=True)
        mark.write_text(time.strftime("%Y-%m-%d %H:%M:%S") + "\n", encoding="utf-8")


_SLOTS: dict[str, str] = {}


def slot_for(wt: Path) -> str:
    return _SLOTS.get(wt.name, r"Local\CalamityGodotR63LM")


def env_for(wt: Path, slot: str) -> dict[str, str]:
    env = dict(os.environ)
    env["CALAMITY_RUN_DIR"] = "r63"
    env["CALAMITY_USER_TAG"] = "calamity-demo-3-r63gate-" + wt.name.replace("calamity-demo-3-", "")
    env["CALAMITY_GODOT_SLOT"] = slot
    return env


def run_chunk(wt: Path, slot: str, n: int, suites: list[str], sha: str, timeout: int) -> dict[str, str]:
    from suites import verdict  # tools/r63/suites.py: the one verdict rule (imported lazily: it sets env defaults on import)
    cmd = [sys.executable, str(ROOT / "tools" / "godot_slot.py"), "--timeout", str(timeout), "--", "--headless", "--audio-driver", "Dummy",
           "--path", str(wt), "-s", "-d", "--remote-debug", "tcp://127.0.0.1:1", "res://addons/gdUnit4/bin/GdUnitCmdTool.gd"]
    for s in suites:
        cmd += ["-a", f"res://tests/{s}.gd"]
    cmd += ["--ignoreHeadlessMode", "-c"]
    t0 = time.time()
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, env=env_for(wt, slot), cwd=str(wt), timeout=timeout + 120)
        plain, timed_out = ANSI.sub("", r.stdout + r.stderr), False
    except subprocess.TimeoutExpired as e:
        plain, timed_out = ANSI.sub("", (e.stdout or b"").decode("utf-8", "replace") if isinstance(e.stdout, bytes) else (e.stdout or "")), True
    (out_dir(sha) / f"chunk_{n:02d}.txt").write_text(plain, encoding="utf-8", newline="\n")
    ok, line = verdict(plain, timed_out)
    m = re.search(r"Overall Summary:\s*(\d+) test cases\s*\|\s*(\d+) errors\s*\|\s*(\d+) failures", line)
    cases, errors, failures = (m.group(1), m.group(2), m.group(3)) if m else ("-", "-", "-")
    verdict_word = "PASS" if ok else ("TIMEOUT" if "TIMEOUT" in line else "CRASH" if "crash" in line else "FAIL")
    return {"chunk": str(n), "verdict": verdict_word, "suites": str(len(suites)), "cases": cases, "errors": errors, "failures": failures,
            "seconds": str(int(time.time() - t0)), "worktree": wt.name, "first": suites[0], "last": suites[-1], "when": time.strftime("%H:%M:%S")}


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] not in ("plan", "run", "table"):
        print(__doc__)
        return 64
    args = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    flags = {a for a in sys.argv[2:] if a.startswith("--") and "=" not in a}
    size = int(args.get("size", "20"))
    assert 1 <= size <= MAX_SIZE, f"--size {size}: a process holds at most {MAX_SIZE} suites"
    sha = git("rev-parse", args.get("commit", "HEAD"), check=True).stdout.strip()
    if sys.argv[1] == "plan":
        ch = make_plan(sha, size)
        for i, c in enumerate(ch, 1):
            print(f"chunk {i:02d}: {len(c)} suites, {c[0]} .. {c[-1]}")
        print(f"{sum(len(c) for c in ch)} suites in {len(ch)} chunks at {sha[:8]}")
        return 0
    if sys.argv[1] == "table":
        rows = read_table(sha)
        print("\t".join(COLS))
        for k in sorted(rows):
            print("\t".join(rows[k][c] for c in COLS))
        tot = [r for r in rows.values()]
        print(f"{len(tot)} chunks recorded; PASS {sum(r['verdict'] == 'PASS' for r in tot)}; failures {sum(int(r['failures']) for r in tot if r['failures'].isdigit())}")
        return 0
    chunks = load_plan(sha, size)
    want = [int(x) for x in args["chunks"].split(",") if x] if args.get("chunks") else list(range(1, len(chunks) + 1))
    done = read_table(sha)
    todo = [n for n in want if 1 <= n <= len(chunks) and ("--redo" in flags or n not in done)]
    print(f"gate chunks at {sha[:8]}: {len(chunks)} chunks; asked {want}; to run {todo}; already recorded {sorted(set(want) & set(done))}", flush=True)
    wts = [MAIN.parent / ("calamity-demo-3-" + w) for w in args.get("wt", "r60s").split(",") if w]
    slots = os.environ.get("CALAMITY_GATE_SLOTS", r"Local\CalamityGodotR63LM,Local\CalamityGodotR63LM2").split(",")
    pairs = [(w, slots[i % len(slots)]) for i, w in enumerate(wts)]  # the same worktree may be named twice (two processes, two slots; Run 57 lesson 7: at most two)
    for w, sl in pairs:
        _SLOTS.setdefault(w.name, sl)
    timeout = int(args.get("timeout", "1500"))
    if todo:
        for w in dict.fromkeys(wts):
            prepare(w, sha, "--no-import" not in flags)
        q: queue.Queue[int] = queue.Queue()
        for n in todo:
            q.put(n)

        def worker(w: Path, sl: str) -> None:
            while True:
                try:
                    n = q.get_nowait()
                except queue.Empty:
                    return
                print(f"{time.strftime('%H:%M:%S')} chunk {n:02d} ({len(chunks[n - 1])} suites) -> {w.name} [{sl}]", flush=True)
                row = run_chunk(w, sl, n, chunks[n - 1], sha, timeout)
                write_row(sha, row)
                print(f"{time.strftime('%H:%M:%S')} chunk {n:02d}: {row['verdict']} {row['cases']} cases, {row['errors']} errors, {row['failures']} failures, {row['seconds']} s ({w.name})", flush=True)

        th = [threading.Thread(target=worker, args=(w, sl)) for w, sl in pairs]
        for t in th:
            t.start()
        for t in th:
            t.join()
    rows = read_table(sha)
    bad = [n for n in want if rows.get(n, {}).get("verdict") != "PASS"]
    print(f"TABLE {out_dir(sha) / 'table.tsv'}: asked {len(want)}, PASS {len(want) - len(bad)}, not PASS {bad}")
    return 0 if not bad else 1


if __name__ == "__main__":
    raise SystemExit(main())
