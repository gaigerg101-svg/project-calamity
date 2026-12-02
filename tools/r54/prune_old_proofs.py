#!/usr/bin/env python3
"""Run 55 forge (GG's OK, 28 Nov 22:07: "Delete old proofs"): deletes ONLY untracked files under proofs/r18 .. proofs/r35 (old walk and capture
screenshots). Tracked files, reports and every other folder are never touched. Prints per-run totals.  python tools/r54/prune_old_proofs.py [--dry]"""
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    dry = "--dry" in sys.argv
    total = 0
    count = 0
    for n in range(18, 36):
        d = ROOT / "proofs" / f"r{n}"
        if not d.is_dir():
            continue
        out = subprocess.run(["git", "-C", str(ROOT), "ls-files", "--others", "-z", "--", f"proofs/r{n}"], capture_output=True).stdout
        files = [f for f in out.decode("utf-8", errors="replace").split("\0") if f]
        size = 0
        for rel in files:
            p = ROOT / rel
            try:
                size += p.stat().st_size
                if not dry:
                    p.unlink()
            except OSError:
                pass
        if not dry:
            for dirpath, dirnames, filenames in os.walk(d, topdown=False):
                if not dirnames and not filenames:
                    try:
                        os.rmdir(dirpath)
                    except OSError:
                        pass
        total += size
        count += len(files)
        print(f"proofs/r{n}: {len(files)} untracked files, {size / 1e9:.2f} GB {'(dry run)' if dry else 'deleted'}", flush=True)
    print(f"TOTAL {count} files, {total / 1e9:.2f} GB {'would be ' if dry else ''}freed", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
