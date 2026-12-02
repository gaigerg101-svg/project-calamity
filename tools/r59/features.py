#!/usr/bin/env python3
"""Run 59 lead (from tools/r58/features.py): the run's entries in feature_list.json (one per feature; `passes` true ONLY for a test that ran green in the final gate).
  python tools/r59/features.py --red=<suite,suite>      (the suites that were red in the gate: their entries get passes false)
  python tools/r59/features.py --check                   (print what would be written, write nothing)
Idempotent: an id that exists is updated in place; nothing else in the file is touched. A test file that does not exist is an error."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
F = ROOT / "feature_list.json"

def _entries() -> list[tuple[str, str, str]]:
    """Run 59: one entry per tests/r59_*_test.gd (id r59.<lane>.<rest>; desc = the suite's first comment line), found at run time."""
    out: list[tuple[str, str, str]] = []
    for p in sorted((ROOT / "tests").glob("r59_*_test.gd")):
        parts = p.stem[len("r59_"):-len("_test")].split("_", 1)
        fid = "r59." + ".".join(parts)
        desc = next((ln.lstrip("#").strip() for ln in p.read_text(encoding="utf-8").splitlines() if ln.startswith("#") and ln.lstrip("#").strip()), p.stem)
        out.append((fid, desc[:300], "tests/" + p.name))
    return out


ENTRIES = _entries()


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    red = {r.strip() for r in args.get("red", "").split(",") if r.strip()}
    check = "--check" in sys.argv
    j = json.loads(F.read_text(encoding="utf-8"))
    feats = j["features"]
    by_id = {f["id"]: f for f in feats}
    missing = [t for _i, _d, t in ENTRIES if not (ROOT / t).exists()]
    if missing and not check:
        print("MISSING test files (nothing written):", missing)
        return 1
    n_new = n_upd = 0
    for fid, desc, test in ENTRIES:
        if not (ROOT / test).exists():
            print("  skip (no test file yet):", fid, test)
            continue
        ok = Path(test).stem not in red
        row = {"id": fid, "desc": desc, "test": test, "passes": ok, "gg_ok": False}
        if fid in by_id:
            by_id[fid].update(row)
            n_upd += 1
        else:
            feats.append(row)
            n_new += 1
    print(f"features: {n_new} new, {n_upd} updated, red: {sorted(red) or 'none'}; total {len(feats)}")
    if not check:
        F.write_text(json.dumps(j, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
