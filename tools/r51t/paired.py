#!/usr/bin/env python3
"""Run 51 lane T: paired seeds, configuration A vs B (batch jsonl files from tools/r51t/batch.py), the seeds both have.

  python tools/r51t/paired.py --a=tagA1,tagA2 --b=tagB1,tagB2 [--names=OFF,ON]

Prints: wins A, wins B on the same seeds; the seeds that flipped; the dodge % per move; the dropped picks (a move that gave up in POSITION).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "proofs" / "r51" / "t"


def load(tags: str) -> dict[int, dict]:
    out: dict[int, dict] = {}
    for t in tags.split(","):
        for ln in (OUT / f"batch_{t}.jsonl").read_text(encoding="utf-8").splitlines():
            if ln.strip():
                f = json.loads(ln)
                out[int(f["seed"])] = f
    return out


def main() -> int:
    a = dict(x[2:].split("=", 1) for x in sys.argv[1:] if x.startswith("--") and "=" in x)
    na, nb = (a.get("names", "A,B").split(",") + ["B"])[:2]
    fa, fb = load(a["a"]), load(a["b"])
    seeds = sorted(set(fa) & set(fb))
    wa = sum(1 for s in seeds if fa[s]["result"] == "won")
    wb = sum(1 for s in seeds if fb[s]["result"] == "won")
    print(f"R51T PAIRED {len(seeds)} seeds ({seeds[0]}-{seeds[-1]}): {na} {wa}/{len(seeds)} = {100 * wa // max(1, len(seeds))} %, "
          f"{nb} {wb}/{len(seeds)} = {100 * wb // max(1, len(seeds))} %")
    print(f"  {na} won, {nb} lost: {[s for s in seeds if fa[s]['result'] == 'won' and fb[s]['result'] != 'won']}")
    print(f"  {nb} won, {na} lost: {[s for s in seeds if fb[s]['result'] == 'won' and fa[s]['result'] != 'won']}")
    for name, fs in ((na, fa), (nb, fb)):
        tot: dict[str, list[int]] = {}
        drop: dict[str, int] = {}
        for s in seeds:
            for mid, m in fs[s].get("moves", {}).items():
                t = tot.setdefault(mid, [0, 0])
                t[0] += int(m["n"])
                t[1] += int(m["hit_him"])
            for m in fs[s].get("_moves", []):
                if m.get("aborted") == "position":
                    drop[m["id"]] = drop.get(m["id"], 0) + 1
        secs = sorted(float(fs[s]["seconds"]) for s in seeds)
        print(f"  {name}: median s {secs[len(secs) // 2]:.0f}; dodged " + ", ".join(
            f"{k} {100 * max(0, v[0] - v[1]) // max(1, v[0])}% ({v[0]})" for k, v in sorted(tot.items())))
        print(f"  {name}: dropped picks " + (", ".join(f"{k} {v}" for k, v in sorted(drop.items())) or "none"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
