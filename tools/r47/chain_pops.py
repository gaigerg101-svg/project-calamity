"""Run 47 lane A: pops at the CLIP CHAINS of the Hall's moves, static (no game run). data/bosses/desire_moves.json lists each attack's poses in play order
(wind-up -> release -> recover); for each neighbouring pair the last drawing of the first clip against the first drawing of the next, by the meter's pop rules
(edge-dark share jump > 0.22 or opaque area change > 30 %), with the new clips (the built extension) and with r15's. A pair is only a pop when the clips are chained
by the move; the move's own stretch (pose_tickmap) and the hold ext in between are not drawings.
  python tools/r47/chain_pops.py [--ext=proofs/r47/a/ext_build]"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
for p in ("tools/r47", "tools/r46"):
    sys.path.insert(0, str(ROOT / p))
import clip_compare as CC  # noqa: E402
import fluid_meter as FM  # noqa: E402

o = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
at = CC.Atlas2(Path(o.get("ext", str(ROOT / "proofs/r47/a/ext_build"))))
mv = json.loads((ROOT / "data/bosses/desire_moves.json").read_text(encoding="utf-8"))
names = list(at.m15["frame_names"]) + list(at.ext["frame_names"])


def feat(i: int) -> tuple[float, int]:
    c = at.cell(i)
    return FM._edge_dark(c), int((c[..., 3] > 0).sum())


def pop(a: int, b: int) -> str:
    ea, aa = feat(a)
    eb, ab = feat(b)
    why = []
    if abs(ea - eb) > FM.OUTLINE_JUMP:
        why.append(f"outline {ea:.2f}->{eb:.2f}")
    if aa and min(aa, ab) > 400 and abs(ab - aa) / max(aa, ab) > FM.AREA_JUMP:
        why.append(f"area {aa}->{ab}")
    return ", ".join(why)


seen = set()
rows = []
for aid, atk in (mv["hall_r18"]["attacks"]).items():
    poses = atk.get("poses", [])
    for x, y in zip(poses, poses[1:]):
        if (x, y) in seen:
            continue
        seen.add((x, y))
        def new(c: str) -> list[int]:
            return at.new_map(c)[0] if c in at.ext["animations"] and at.ext["animations"][c].get("r47") else at.old_map(c)

        for tag, get in (("R37", at.old_map), ("R47", new)):
            try:
                mx, my = get(x), get(y)
            except KeyError:
                continue
            a, b = mx[-1], my[0]
            rows.append((x, y, tag, a, b, pop(a, b) if a != b else "same drawing"))
for x, y, tag, a, b, w in sorted(rows):
    print(f"{x:20s} -> {y:20s} {tag}  #{a} {names[a][:22]:22s} -> #{b} {names[b][:22]:22s}  {w or 'ok'}")
