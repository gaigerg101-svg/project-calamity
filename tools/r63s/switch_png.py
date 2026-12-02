#!/usr/bin/env python3
"""Run 63 lane S: one picture of the measure walks' music switches, before (row OFF) over after (R63 SMOOTH ON, the shadow director).

  python tools/r63s/switch_png.py <out.png> <walk dir> [<walk dir> ...]

Each walk is a band: the top line BEFORE, the bottom line AFTER; a mark per switch at its time, its width the fade (s), red when the fade is
under 1.5 s (not a death or a boss start) or when it comes under 20 s after the last non-boss switch; boss-zone switches grey.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import music_switches as ms  # noqa: E402


def main() -> int:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    out = Path(sys.argv[1])
    walks = [Path(a) for a in sys.argv[2:]]
    fig, axes = plt.subplots(len(walks), 1, figsize=(12, 1.7 * len(walks) + 0.6))
    if len(walks) == 1:
        axes = [axes]
    for ax, w in zip(axes, walks):
        m = json.loads((w / "walk_log.json").read_text(encoding="utf-8"))["r60m_music"]
        for y, rec, label in ((1.0, m, "before"), (0.0, m.get("r63s_shadow") or {}, "after")):
            if not rec:
                continue
            res = ms.analyse(rec)
            bad = {id(b) for _, b in res["close"]} | {id(r) for r in res["short"]}
            for r in res["rows"]:
                col = "#999999" if r["boss"] else ("#d62728" if id(r) in bad else "#1f77b4")
                ax.barh(y, max(0.6, r["fade"]), left=r["t"], height=0.55, color=col, edgecolor="black", linewidth=0.3)
            ax.text(-4, y, f"{label}: {res['switches_outside_bosses']} switches, {res['pairs_under_20s']} < 20 s, {res['fades_under_1_5s']} short",
                    ha="right", va="center", fontsize=7)
        ax.set_yticks([])
        ax.set_ylim(-0.6, 1.6)
        ax.set_xlim(0, max(60.0, float(m.get("clock_s", 60.0))))
        ax.set_title(w.name + "  (blue = a switch that passes, red = under 20 s after the last or a fade under 1.5 s, grey = boss; width = fade s)", fontsize=8)
        ax.tick_params(labelsize=7)
    axes[-1].set_xlabel("game seconds", fontsize=8)
    fig.tight_layout()
    fig.subplots_adjust(left=0.27)
    out.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out, dpi=100)
    print(out.resolve())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
