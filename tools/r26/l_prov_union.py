#!/usr/bin/env python3
"""Run 26 lane L: resolve a merge conflict in art/kit/provenance.json as the union of both sides (theirs wins per key only where ours lacks it)."""
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def stage(n: int) -> dict:
    return json.loads(subprocess.check_output(["git", "show", f":{n}:art/kit/provenance.json"], cwd=ROOT).decode("utf-8"))


o, t = stage(2), stage(3)
for k, v in t.items():
    o.setdefault(k, v)
(ROOT / "art/kit/provenance.json").write_text(json.dumps(o, indent=1, sort_keys=True), encoding="utf-8", newline="\n")
print(len(o))
