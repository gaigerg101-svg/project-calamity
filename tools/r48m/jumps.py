"""Run 48 M item 2: every adjacent-drawing jump of >= 70 % (the meter's _diff: differing pixels over the union silhouette, best +-4 px shift) where the drawing
shown after the jump (or before it) holds 1-2 ticks, in M's Run 47 clips (cloister, fall) on the clip maps AND the game's as-played move maps.
  python tools/r48m/jumps.py [--tickmaps=proofs/r48/f/tickmaps_m_on.json] [--phases=cloister,fall] [--min=70] [--ext=assets/bosses/desire_r47]
Prints one line per unique drawing pair (a -> b), sorted by its POSE step (1 - IoU of the silhouettes at the best shift: the meter's % is mostly re-drawn
texture), its meter %, the holds around it, where it plays and whether a/b are r15 or extension drawings."""
from __future__ import annotations
import json, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/r47f"))
sys.path.insert(0, str(ROOT / "tools/r46"))
import fluid_meter as fm  # noqa: E402
from clip_check import Sheets, rle  # noqa: E402
sys.path.insert(0, str(Path(__file__).parent))
from inbetween import pose  # noqa: E402


def main(argv: list[str]) -> int:
    args = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    sh = Sheets(Path(args.get("ext", str(ROOT / "assets/bosses/desire_r47"))))
    lo = float(args.get("min", "70"))
    phases = args.get("phases", "cloister,fall").split(",")
    clips = [c for p in phases for c in sh.ext["phases"].get(p, [])]
    maps: dict[str, list[int]] = {}
    for c in clips:
        a = sh.ext["animations"][c]
        maps[c] = [int(v) for v in a["tick_to_frame"]]
        if a.get("ext"):
            maps[c + ".ext"] = [int(v) for v in a["ext"]]
    tmp = args.get("tickmaps", str(ROOT / "proofs/r48/f/tickmaps_m_on.json"))
    if tmp and Path(tmp).exists():
        tm = json.loads(Path(tmp).read_text(encoding="utf-8"))
        for key, row in tm["rows"].items():
            mp = [int(v) for v in row["map"]]
            if any(i >= sh.base for i in mp):
                maps["move:" + key] = mp
    cache: dict[tuple[int, int], float] = {}
    hits: dict[tuple[int, int], dict] = {}
    for name, m in maps.items():
        seq, holds = rle(m)
        for i in range(len(seq) - 1):
            a, b = seq[i], seq[i + 1]
            if a < sh.base and b < sh.base:
                continue  # r15 to r15: not ours
            if (a, b) not in cache:
                cache[(a, b)] = fm._diff(sh.cell(a), sh.cell(b))
            d = cache[(a, b)]
            if d < lo or (holds[i] > 2 and holds[i + 1] > 2):
                continue
            h = hits.setdefault((a, b), {"d": d, "where": [], "holds": set()})
            h["where"].append(name)
            h["holds"].add((holds[i], holds[i + 1]))
    nm = sh.names
    for (a, b), h in hits.items():
        h["pose"] = pose(sh.cell(a), sh.cell(b))
    big = 0
    for (a, b), h in sorted(hits.items(), key=lambda kv: -kv[1]["pose"]):
        tag = lambda i: ("x:" if i >= sh.base else "r15:") + str(nm[i])  # noqa: E731
        where = sorted(set(w.split("/")[0] for w in h["where"]))
        big += h["pose"] >= 0.45
        print(f"pose {h['pose']:.2f}  {h['d']:5.1f}%  {a}->{b}  {tag(a)} -> {tag(b)}  holds {sorted(h['holds'])}  in {', '.join(where[:6])}{' ...' if len(where) > 6 else ''}")
    print(f"jumps >= {lo}% on a 1-2 tick drawing: {len(hits)} pairs over {len(maps)} maps; {big} with a pose step >= 0.45 (1 - IoU)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
