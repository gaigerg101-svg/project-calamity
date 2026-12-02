#!/usr/bin/env python3
"""Run 20 lane B (GG live 11:05: "more polish all around with basic attack animations"; the lead: pops between drawings, recoveries that
snap back to idle): measure every fight clip's drawing-to-drawing jumps (IoU of the opaque masks on the shared anchor) and the jump from
each recovery's last drawing to the loop the code plays next; where a jump is a POP (IoU under 0.45 inside a clip, under 0.5 into the
loop), put an existing drawing of the SAME FORM between them that is closer to both (few poses, many patterns: no new drawing). The clip's
length never changes: the bridge takes 2 ticks from the longer side (4 at a clip's end).

  python tools/r20/b_bridge_clips.py [--apply] [--report out.json]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
META = ROOT / "assets/bosses/desire_r15/desire.json"
SHEET = ROOT / "assets/bosses/desire_r15/desire.png"

FAMILY = {
    "tall": ["p1_"],
    "sky": ["p3_"],
    "crawl": ["crawl", "m_", "rake_", "stoop_", "grasp_", "shed_", "rain_", "scythe_"],
}
FIGHT_CLIPS = {
    "tall": ["p1_cast_a", "p1_cast_b", "p1_cast_c", "p1_cast_a_release", "p1_cast_b_release", "p1_cast_c_release", "p1_cast_recover",
             "p1_lunge_windup", "p1_lunge", "p1_lunge_recover", "p1_hurt", "p1_stagger", "p1_blink_in"],
    "sky": ["p3_cast_open", "p3_cast_open_recover", "p3_eyes", "p3_eyes_recover", "p3_plunge_windup", "p3_plunge", "p3_plunge_recover",
            "p3_curtain", "p3_lance", "p3_hurt", "p3_stagger"],
    "crawl": ["rake_windup", "rake_strike", "rake_recover", "rake_back_windup", "rake_back_strike", "rake_back_recover", "stoop_windup",
              "stoop_strike", "stoop_recover", "grasp_windup", "grasp_strike", "grasp_recover", "shed_windup", "shed_strike", "shed_recover",
              "rain_windup", "rain_strike", "rain_recover", "scythe_windup", "scythe_strike", "scythe_recover", "m_windup", "m_strike", "m_hurt"],
}
NEXT_LOOP = {"tall": "p1_idle", "sky": "p3_glide", "crawl": "crawl"}
POP_IN = 0.45
POP_OUT = 0.5


def main() -> int:
    apply = "--apply" in sys.argv
    m = json.loads(META.read_text(encoding="utf-8"))
    img = np.array(Image.open(SHEET).convert("RGBA"))
    cw, ch = m["cell"]
    cols = m["atlas_cols"]
    cache: dict[int, np.ndarray] = {}

    def mask(f: int) -> np.ndarray:
        if f not in cache:
            x = (f % cols) * cw
            y = (f // cols) * ch
            cache[f] = img[y:y + ch, x:x + cw, 3] > 128
        return cache[f]

    def iou(a: int, b: int) -> float:
        A, B = mask(a), mask(b)
        u = (A | B).sum()
        return float((A & B).sum() / u) if u else 1.0

    anims = m["animations"]
    report = []
    for fam, clips in FIGHT_CLIPS.items():
        pool = sorted({f for k, v in anims.items() if any(k.startswith(p) for p in FAMILY[fam]) for f in v["tick_to_frame"]})
        pool = [f for f in pool if mask(f).sum() > 200]

        def best_bridge(p: int, q: int) -> tuple[int, float]:
            best, score = -1, -1.0
            for d in pool:
                if d in (p, q):
                    continue
                s = min(iou(p, d), iou(d, q))
                if s > score:
                    best, score = d, s
            return best, score

        loop_first = anims[NEXT_LOOP[fam]]["tick_to_frame"][0]
        for k in clips:
            if k not in anims:
                continue
            t = list(anims[k]["tick_to_frame"])
            changed = False
            # inside the clip
            i = 1
            while i < len(t):
                p, q = t[i - 1], t[i]
                if p != q and iou(p, q) < POP_IN:
                    d, s = best_bridge(p, q)
                    if d >= 0 and s > iou(p, q) + 0.08:
                        # 2 ticks from the longer side's run
                        j0 = i - 1
                        while j0 > 0 and t[j0 - 1] == p:
                            j0 -= 1
                        j1 = i
                        while j1 + 1 < len(t) and t[j1 + 1] == q:
                            j1 += 1
                        left_run, right_run = i - j0, j1 - i + 1
                        if max(left_run, right_run) >= 4:
                            if left_run >= right_run:
                                t[i - 2], t[i - 1] = d, d
                            else:
                                t[i], t[i + 1] = d, d
                            report.append({"clip": k, "at": i, "from": p, "to": q, "iou": round(iou(p, q), 2), "bridge": d, "bridge_iou": round(s, 2)})
                            changed = True
                            i += 2
                            continue
                i += 1
            # into the loop the code plays next (recoveries, hurts, staggers)
            if not anims[k].get("loop", False) and (k.endswith("recover") or k.endswith("hurt") or k.endswith("stagger") or k in ("p3_curtain", "p3_lance", "p1_blink_in")):
                last = t[-1]
                if last != loop_first and iou(last, loop_first) < POP_OUT:
                    d, s = best_bridge(last, loop_first)
                    run = 1
                    while run < len(t) and t[-1 - run] == last:
                        run += 1
                    if d >= 0 and s > iou(last, loop_first) + 0.06 and run >= 4:
                        for j in range(1, min(5, run)):
                            t[-j] = d
                        report.append({"clip": k, "at": "end", "from": last, "to": loop_first, "iou": round(iou(last, loop_first), 2), "bridge": d, "bridge_iou": round(s, 2)})
                        changed = True
            if changed and apply:
                anims[k]["tick_to_frame"] = t
                anims[k]["r20b_bridged"] = True
    for r in report:
        print(r)
    if "--report" in sys.argv:
        Path(sys.argv[sys.argv.index("--report") + 1]).write_text(json.dumps(report, indent=1))
    if apply:
        META.write_text(json.dumps(m, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
        print("applied", len(report))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
