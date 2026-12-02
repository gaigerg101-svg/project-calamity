"""Run 47 lane A (agreed with M, 17:20): the Cloister's `crawl` loop, 16 drawings instead of 8 (assets/bosses/desire_r47/src/cloister/crawl_loop + crawl.clip.json).

Why: r15's crawl is 8 drawings x 6 ticks, and DesireVisual's CRAWL PACE slows it to half speed when the monster barely moves: each drawing then shows 10-12 ticks = 5
drawings/s, under the idle bar (7.5/s) in the as-played census (the Cloister's real failing id: 56 plays, 4.9 failing seconds). A gait cycle with twice the drawings (3 ticks each at
the clip's own tempo) is 10/s at the slowest pace. crawl_fast and m_idle stay r15's.

  python tools/r47/build_crawl.py [--take=crawl_t1]
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean_desire as CD  # noqa: E402

take = "crawl_t1"
for a in sys.argv[1:]:
    if a.startswith("--take="):
        take = a.split("=", 1)[1]
meta = CD.build_segment(CD.TAKES / take, "crawl_loop", "crawl", "monster", 721, 721, {"loop": "", "ticks": "48", "kind": "idle", "ramp-clip": "crawl"}, CD.DEFAULT_OUT)
d = CD.DEFAULT_OUT / "cloister" / "crawl_loop"
CD.sheet(d)
CD.strip_png(d)
CD.write_clip("crawl", "monster", ["crawl_loop"], None, True, "idle", CD.DEFAULT_OUT)
print(meta["n"], "new drawings; holds", meta["holds"])
