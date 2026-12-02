"""Run 64 lead: stage a ref's code + art into GG's GitHub clone (docs/goal64/GITHUB_PLAN.md). No history, no captures, his files win,
every file < 100 MB, a secret scan (prints only file names, never a match). Does NOT commit or push.

  python tools/r64/gh_stage.py <ref> [--clone=C:/Users/gaige/calamity-gh]
"""
from __future__ import annotations

import io
import re
import subprocess
import sys
import tarfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
INCLUDE = ["game", "rooms", "data", "art", "assets", "audio", "addons", "tools", "tests", "trailer", "project.godot", "export_presets.cfg",
           "icon.svg", "icon.svg.import", ".gitignore", "CREDITS.md", "init.ps1"]
HIS = {"README.md", "PLAN.md", "title.png", "trailer/README.md"}
LIMIT = 100 * 1024 * 1024
SECRET = re.compile(rb"(api[_-]?key|secret|token|password)\s*[:=]\s*['\"][A-Za-z0-9_\-]{16,}|sk-[A-Za-z0-9]{20,}|gh[pousr]_[A-Za-z0-9]{30,}|AKIA[0-9A-Z]{16}", re.I)


def main() -> int:
    ref = sys.argv[1]
    clone = Path(next((a[8:] for a in sys.argv if a.startswith("--clone=")), "C:/Users/gaige/calamity-gh"))
    data = subprocess.run(["git", "-C", str(ROOT), "archive", "--format=tar", ref, "--", *INCLUDE], capture_output=True, check=True).stdout
    big, hits, n, total = [], [], 0, 0
    with tarfile.open(fileobj=io.BytesIO(data)) as tf:
        for m in tf.getmembers():
            if not m.isfile() or m.name in HIS:
                continue
            if m.size >= LIMIT:
                big.append(m.name)
                continue
            b = tf.extractfile(m).read()
            if m.size < 2_000_000 and SECRET.search(b):
                hits.append(m.name)
            out = clone / m.name
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_bytes(b)
            n += 1
            total += m.size
    print("STAGED %d files, %.2f GB; over 100 MB skipped: %s; secret-pattern files: %d %s" % (n, total / 1e9, big or "none", len(hits), hits))
    return 1 if hits else 0


if __name__ == "__main__":
    sys.exit(main())
