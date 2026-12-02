#!/usr/bin/env python3
"""Run 26 lane L (L3, the Chapel's signature light): the rose window's colours laid on the floor as light.

The window's own glass (the manifest's light box of the rose window, art/arenas/trials/chapel/props.json "window_2", its lit panes in
far_emit.png) is read column by column: each column's colour is the one most of its lit panes have (a column with no lit pane takes its
neighbour's colour), runs shorter than MIN_RUN px merge into their neighbour (blocks of colour, never a dotted strip), and the colours are
stretched to the pool's width. The pool is SOLID flat colour, its two ends in flat steps and its rows stepping down from the walk line (ROW_K),
at a light's strength (TINT x the glass colour): the game adds it over the floor picture, under every actor. Writes art/arenas/trials/chapel/rose_pool.png (W x ROWS, A = 255).

    python tools/r26/l_rose.py [--w_k=2.0] [--tint=0.8]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "art" / "arenas" / "trials" / "chapel"
sys.path.insert(0, str(ROOT / "tools" / "r18"))
import kit  # noqa: E402

ITEM = "window_2"
ROWS = 10
MIN_RUN = 4
END_STEPS = [0.33, 0.66]  # each end steps up in flat steps (END_FRAC of the width each), no dither
END_FRAC = 0.09
ROW_K = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.6, 0.3]  # the floor's whole top slab lit (its stones are the surface seen from above), its last rows fading  # the floor's top rows (the walk line) brightest, flat steps down its face


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    w_k = float(args.get("w_k", "2.0"))
    tint = float(args.get("tint", "0.8"))
    man = json.loads((ART / "props.json").read_text(encoding="utf-8"))
    it = next(i for i in man["items"] if i["id"] == ITEM)
    bx, by, bw, bh = (int(v) for v in it["light"]["box"])
    # the glass's own lit colours: the emissive mask (tools/r25/l_emissive.py: the window's brightest panes at their own hue), per column the
    # colour most of its lit panes have (the plate's glass is dark: its lit panes are what reads as the window's colour)
    emit = Image.open(ART / f"{it.get('layer', 'far')}_emit.png").convert("RGBA")
    px = emit.load()
    cols: list[tuple[int, int, int] | None] = []
    for x in range(bx, bx + bw):
        cnt: dict[tuple[int, int, int], int] = {}
        for y in range(by, by + bh):
            r, g, b, a = px[x, y]
            if a == 255:
                cnt[(r, g, b)] = cnt.get((r, g, b), 0) + 1
        cols.append(max(cnt, key=lambda k: cnt[k]) if cnt else None)
    # the lead between the panes: a column with no glass takes its nearest coloured neighbour
    for i in range(len(cols)):
        if cols[i] is None:
            for d in range(1, len(cols)):
                for j in (i - d, i + d):
                    if 0 <= j < len(cols) and cols[j] is not None:
                        cols[i] = cols[j]
                        break
                if cols[i] is not None:
                    break
    # blocks of colour: a run shorter than MIN_RUN takes its left neighbour's colour (never a stripe of single pixels)
    runs: list[list] = []
    for c in cols:
        if runs and runs[-1][0] == c:
            runs[-1][1] += 1
        else:
            runs.append([c, 1])
    merged: list[list] = []
    for c, n in runs:
        if merged and (n < MIN_RUN or merged[-1][1] < MIN_RUN):
            merged[-1][1] += n
        else:
            merged.append([c, n])
    flat: list[tuple[int, int, int]] = []
    for c, n in merged:
        flat += [c] * n
    w = int(round(len(flat) * w_k / 4.0)) * 4
    out = Image.new("RGBA", (w, ROWS), (0, 0, 0, 255))
    op = out.load()
    end = max(2, int(round(w * END_FRAC)))
    for x in range(w):
        c = flat[min(len(flat) - 1, int(x * len(flat) / w))]
        e = min(x, w - 1 - x) // end  # which end step this column is in (0, 1, then the middle)
        k = tint * (END_STEPS[e] if e < len(END_STEPS) else 1.0)
        for y in range(ROWS):
            kk = k * ROW_K[y]
            op[x, y] = (round(c[0] * kk), round(c[1] * kk), round(c[2] * kk), 255)
    dst = ART / "rose_pool.png"
    out.save(dst)
    kit.record(dst, "tools/r26/l_rose.py", [f"derived: far.png {ITEM} glass colours by column (its light box), blocks >= {MIN_RUN} px"])
    print(f"L ROSE {w}x{ROWS} blocks {[(('#%02x%02x%02x' % tuple(c)), n) for c, n in merged]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
