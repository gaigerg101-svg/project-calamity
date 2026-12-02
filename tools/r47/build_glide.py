"""Run 47 lane A: the Fall's p3_glide (the Fall's main loop: 30 of its 59 fight seconds), the same new loop as the Hall's p1_drift (r15 plays the same six drawings at 8 ticks
for both: 7.5/s, the idle bar's exact floor, so a single hit-stop freeze fails the play). assets/bosses/desire_r47/src/fall/glide_loop + p3_glide.clip.json (M's folder, agreed:
M has no p3_glide).   python tools/r47/build_glide.py"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clean_desire as CD  # noqa: E402

meta = CD.build_segment(CD.TAKES / "drift_t4", "glide_loop", "p3_glide", "winged", 768, 768,
                        {"loop": "", "pingpong": "", "keep": "0,1,2,3,4,5", "ticks": "48", "kind": "idle", "ramp-clip": "p3_glide"}, CD.DEFAULT_OUT)
CD.write_clip("p3_glide", "winged", ["glide_loop"], None, True, "idle", CD.DEFAULT_OUT)
print(meta["n"], "new drawings, holds", meta["holds"])
