"""Run 23 lane A: for a snap a -> b (clip:index), rank every approved hero drawing X by max(shift(a,X), shift(X,b)) (the audit's metric).
  python tools/r23/a_mid_search.py sword_down_down:3 jump_land:3 [--top 12]
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import a_pairshift as ps  # noqa: E402

a, b = sys.argv[1], sys.argv[2]
top = int(sys.argv[sys.argv.index("--top") + 1]) if "--top" in sys.argv else 12
ma, mb = ps.mask(a), ps.mask(b)
res = []
for jp in sorted((ps.ROOT / "data/anim/hero_pl").glob("*.json")):
    try:
        j = json.load(open(jp))
        n = len(j["holds"])
        if not (ps.ROOT / "assets/approved/hero_pl" / f"{jp.stem}.png").exists():
            continue
    except Exception:
        continue
    for i in range(n):
        s = f"{jp.stem}:{i}"
        try:
            mx = ps.mask(s)
        except Exception:
            continue
        if mx.sum() < 50:
            continue
        s1, s2 = ps.shift(ma, mx), ps.shift(mx, mb)
        d1, d2 = max(map(abs, s1)), max(map(abs, s2))
        res.append((max(d1, d2), d1 + d2, s, s1, s2))
res.sort()
print("direct", ps.shift(ma, mb))
for r in res[:top]:
    print("%3d %3d %-28s %s %s" % r)
