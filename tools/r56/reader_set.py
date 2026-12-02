#!/usr/bin/env python3
"""Run 56 lead: one blind-reader round's set (docs/goal56/READER_PROMPT.md; ANSWERS 7a). The lead runs the readers, never a builder.

  python tools/r56/reader_set.py --grids=<dir with lane T's grid_*.png> --round=<baseline|b1|final> --out=<a neutral folder OUTSIDE the project>

Copies the grids (already under neutral names; the key file is NOT copied) to <out>/<round letter><random>/strip_NN.png in name order, and
writes proofs/r56/readers/<round>/paths.txt (strip -> source grid) and prompt.txt (the reader's whole prompt, paths filled in). A reader gets
ONLY prompt.txt's text: never a lesson's name, a room's name, "before" / "after" in a path, or the key. Two separate readers a round.
"""
from __future__ import annotations

import random
import shutil
import string
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    grids = sorted(Path(args["grids"]).glob("grid_*.png"))
    assert grids, f"no grid_*.png in {args['grids']}"
    rnd = args["round"]
    tag = "".join(random.choice(string.ascii_lowercase) for _ in range(6))
    dst = Path(args["out"]) / f"set_{tag}"
    dst.mkdir(parents=True, exist_ok=False)
    rec = ROOT / "proofs" / "r56" / "readers" / rnd
    rec.mkdir(parents=True, exist_ok=True)
    paths, lines = [], []
    for i, g in enumerate(grids, 1):
        p = dst / f"strip_{i:02d}.png"
        shutil.copyfile(g, p)
        paths.append(p.as_posix())
        lines.append(f"strip_{i:02d}.png <- {g.as_posix()}")
    (rec / "paths.txt").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    doc = (ROOT / "docs" / "goal56" / "READER_PROMPT.md").read_text(encoding="utf-8")
    block = doc.split("```text", 1)[1].split("```", 1)[0].strip("\n")
    assert "{PATHS}" in block
    prompt = block.replace("{PATHS}", "\n".join(paths))
    (rec / "prompt.txt").write_text(prompt + "\n", encoding="utf-8", newline="\n")
    print(f"{len(paths)} strips in {dst.as_posix()}")
    print(f"prompt: {(rec / 'prompt.txt').as_posix()}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
