"""Run 48 M: which contract key ticks (tests/r17_b_hall_test.gd CLIPS, the Run 17 contract) start no new drawing in the built R47 extension.
python tools/r48m/keyticks.py [--ext=assets/bosses/desire_r47/desire_r47.json]  -> one line per clip in the contract that the extension replaces."""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def contract() -> dict:
    """clip -> (ticks, starts, fewest drawings), parsed from the test's CLIPS (the numbers the gate holds the clips to)."""
    src = (ROOT / "tests/r17_b_hall_test.gd").read_text(encoding="utf-8")
    out = {}
    for m in re.finditer(r'&"(\w+)": \[(\d+), \[([\d, ]*)\], (\d+)\]', src):
        out[m.group(1)] = (int(m.group(2)), [int(x) for x in m.group(3).split(",") if x.strip()], int(m.group(4)))
    return out


def main(argv: list[str]) -> int:
    args = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    ext = json.loads((ROOT / args.get("ext", "assets/bosses/desire_r47/desire_r47.json")).read_text(encoding="utf-8"))
    anims = ext["animations"]
    bad = 0
    for clip, (ticks, starts, fewest) in contract().items():
        if clip not in anims:
            continue
        m = anims[clip]["tick_to_frame"]
        miss = [s for s in starts if 0 < s < len(m) and m[s] == m[s - 1]]
        runs, run, longest = [], 0, 0
        for i in range(len(m)):
            run = run + 1 if i > 0 and m[i] == m[i - 1] else 1
            longest = max(longest, run)
        bounds = [i for i in range(len(m)) if i == 0 or m[i] != m[i - 1]]
        ok = not miss and len(m) == ticks and len(set(m)) >= fewest and longest <= 12
        bad += 0 if ok else 1
        print(f"{'OK ' if ok else 'BAD'} {clip:18s} ticks {len(m)}/{ticks} drawings {len(set(m))} longest {longest} missing keys {miss} starts {bounds}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
