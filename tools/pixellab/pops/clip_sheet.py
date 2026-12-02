#!/usr/bin/env python3
"""clip_sheet: a 3x contact sheet of hero clips (every drawing, one row per clip), with per-drawing numbers (body px, leather, trim, height)
and the anchor (feet) marked. Run 10 lane A.

    python -I tools/pixellab/pops/clip_sheet.py out.png clip [clip ...] [--k=3] [--bg=#5a5a6e]
    a clip may be "name@dir/strip.png" to show a strip that is not installed yet (same JSON cell / anchor as "name").
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clip_measure as cm  # noqa: E402


def main() -> int:
    out = Path(sys.argv[1])
    k = 3
    bg = (70, 72, 88, 255)
    clips = []
    for a in sys.argv[2:]:
        if a.startswith("--k="):
            k = int(a[4:])
        elif a.startswith("--bg="):
            h = a[5:].lstrip("#")
            bg = (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
        else:
            clips.append(a)
    ic = cm.idle_colours()
    rows = []
    for c in clips:
        name, _, alt = c.partition("@")
        info = json.loads((cm.CLIPS / f"{name}.json").read_text(encoding="utf-8"))
        strip = Image.open(alt if alt else cm.STRIPS / f"{name}.png").convert("RGBA")
        cw, ch = info["cell"]
        n = strip.width // cw
        frs = [strip.crop((i * cw, 0, (i + 1) * cw, ch)) for i in range(n)]
        rows.append((c if not alt else f"{name} from {alt}", frs, info))
    cw = max(f.width for _, fr, _ in rows for f in fr)
    ch = max(f.height for _, fr, _ in rows for f in fr)
    lab = 14
    W = max(len(fr) for _, fr, _ in rows) * (cw * k + 4) + 4
    H = len(rows) * (ch * k + lab * 2 + 6) + 4
    sheet = Image.new("RGBA", (W, H), (30, 30, 36, 255))
    d = ImageDraw.Draw(sheet)
    y = 4
    for name, fr, info in rows:
        d.text((4, y), name, fill=(255, 255, 255, 255))
        anc = info["anchor"]
        holds = info["holds"]
        for i, f in enumerate(fr):
            x = 4 + i * (cw * k + 4)
            cell = Image.new("RGBA", f.size, bg)
            cell.alpha_composite(f)
            big = cell.resize((f.width * k, f.height * k), Image.NEAREST)
            sheet.paste(big, (x, y + lab))
            # anchor (feet) mark
            ax, ay = anc[0] * k, anc[1] * k
            d.line([(x + ax - 6, y + lab + ay + k), (x + ax + 6, y + lab + ay + k)], fill=(255, 80, 80, 255))
            m = cm.measure(np.array(f), (anc[0], anc[1]), ic)
            hold = holds[i] if i < len(holds) else "?"
            d.text((x + 2, y + lab + f.height * k + 1), f"d{i} h{hold} px{m.get('px', 0)} L{m.get('leather', 0)} T{m.get('trim', 0)} H{m.get('h', 0)}", fill=(220, 220, 160, 255))
        y += ch * k + lab * 2 + 6
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
