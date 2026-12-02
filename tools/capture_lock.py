#!/usr/bin/env python3
"""Run 06: captures (Movie Maker, windowed Godot) one at a time across the lanes' worktrees.

The lock is ONE file in the main checkout: C:/Users/gaige/calamity-demo-3/logs/r6_signals/capture.lock (created with O_EXCL; it holds
the owner, pid and start time). A lock older than --stale seconds (default 900) is taken over (its holder died). Lane A goes first:
lanes B and C wait --yield seconds (default 20) after the lock frees before taking it, so a waiting lane A wins the race.

CLI (call it by its absolute path from any worktree; the command runs in the current directory):
  python C:/Users/gaige/calamity-demo-3/tools/capture_lock.py --who A -- python tools/capture.py --scene ... --tape ... --out ...
  python C:/Users/gaige/calamity-demo-3/tools/capture_lock.py --status
Exit code = the command's.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
from pathlib import Path

LOCK = Path("C:/Users/gaige/calamity-demo-3/logs/r6_signals/capture.lock")


def _age(p: Path) -> float:
    try:
        return time.time() - p.stat().st_mtime
    except OSError:
        return 0.0


def acquire(who: str, stale: float, wait: float, yield_s: float) -> None:
    LOCK.parent.mkdir(parents=True, exist_ok=True)
    t0 = time.time()
    was_held = False
    while True:
        try:
            if was_held and who.upper() != "A" and yield_s > 0:
                time.sleep(yield_s)
                was_held = False
                continue
            fd = os.open(str(LOCK), os.O_CREAT | os.O_EXCL | os.O_WRONLY)
            os.write(fd, json.dumps({"who": who, "pid": os.getpid(), "t": time.strftime("%H:%M:%S")}).encode())
            os.close(fd)
            return
        except FileExistsError:
            if _age(LOCK) > stale:
                print(f"capture_lock: stale lock ({int(_age(LOCK))} s): taking it over", flush=True)
                try:
                    LOCK.unlink()
                except OSError:
                    pass
                continue
            if time.time() - t0 > wait:
                raise SystemExit(f"capture_lock: still held after {int(wait)} s: {LOCK.read_text(errors='ignore')}")
            was_held = True
            time.sleep(3)


def release() -> None:
    try:
        LOCK.unlink()
    except OSError:
        pass


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--who", default="?")
    ap.add_argument("--stale", type=float, default=900.0)
    ap.add_argument("--wait", type=float, default=1800.0)
    ap.add_argument("--yield", dest="yield_s", type=float, default=20.0)
    ap.add_argument("--status", action="store_true")
    ap.add_argument("cmd", nargs=argparse.REMAINDER)
    a = ap.parse_args()
    if a.status:
        print(LOCK.read_text(errors="ignore") if LOCK.exists() else "free")
        return 0
    cmd = a.cmd[1:] if a.cmd and a.cmd[0] == "--" else a.cmd
    if not cmd:
        ap.error("no command")
    acquire(a.who, a.stale, a.wait, a.yield_s)
    try:
        return subprocess.call(cmd)
    finally:
        release()


if __name__ == "__main__":
    raise SystemExit(main())
