"""Run 51 lane Q: a per-tick strip of one audit capture (tools/r51q/audit_capture.py), one cell per game tick at 1x, cropped on the boss.
  python tools/r51q/audit_strip.py <capture dir> --ticks=a:b [--wrap=12] [--out=<png>] [--pad=24] [--crop=x,y,w,h] [--every=1] [--follow=1]
The crop (screen px) is the union of his drawn box over the ticks + pad, clamped to the 640 x 360 frame (or --crop). --follow=1 centres each cell
on his drawn box instead (for a long flight). Over each cell: a 1 px cyan line on the footing row he stands on or flies over (his feet must not
pass it), a 1 px yellow corner where his drawn box is. Under each cell: the tick, the brain state's first letters, clip:frame
(yellow when the drawing changed this tick). Shot t<k>.png is the frame the game showed on tick k."""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

BG = (40, 44, 58, 255)


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opt = {a.split("=", 1)[0][2:]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[1:] if a.startswith("--")}
    d = Path(args[0])
    rows = {}
    for ln in (d / "log.jsonl").read_text(encoding="utf-8").splitlines():
        if ln.strip():
            r = json.loads(ln)
            rows[int(r["k"])] = r
    a, b = (opt.get("ticks", "0:100000").split(":") + [""])[:2]
    t0, t1 = int(a or 0), int(b or 100000)
    every = int(opt.get("every", "1"))
    ks = [k for k in sorted(rows) if t0 <= k < t1 and (k - t0) % every == 0 and (d / f"t{k:05d}.png").exists()]
    if not ks:
        print("no ticks")
        return 2
    pad = int(opt.get("pad", "24"))
    follow = opt.get("follow") == "1"

    def sbox(r: dict) -> list[int] | None:
        bb, v = r.get("bb") or [], r.get("view") or []
        if not bb or not v:
            return None
        return [bb[0] - v[0], bb[1] - v[1], bb[2] - v[0], bb[3] - v[1]]

    boxes = [sbox(rows[k]) for k in ks]
    boxes = [x for x in boxes if x]
    if "crop" in opt:
        cx, cy, cw, ch = [int(v) for v in opt["crop"].split(",")]
    elif boxes:
        if follow:
            cw = min(640, max(x[2] - x[0] for x in boxes) + 2 * pad)
            ch = min(360, max(x[3] - x[1] for x in boxes) + 2 * pad)
            cx = cy = 0
        else:
            x0 = max(0, min(x[0] for x in boxes) - pad)
            y0 = max(0, min(x[1] for x in boxes) - pad)
            x1 = min(640, max(x[2] for x in boxes) + pad)
            y1 = min(360, max(x[3] for x in boxes) + pad)
            cx, cy, cw, ch = x0, y0, max(16, x1 - x0), max(16, y1 - y0)
    else:
        cx, cy, cw, ch = 0, 0, 640, 360
    wrap = int(opt.get("wrap", "12"))
    lab = 20
    W = min(wrap, len(ks)) * (cw + 1) + 1
    H = ((len(ks) + wrap - 1) // wrap) * (ch + lab + 1) + 14
    sheet = Image.new("RGBA", (W, H), BG)
    dr = ImageDraw.Draw(sheet)
    dr.text((2, 1), f"{d.name} ticks {ks[0]}..{ks[-1]} every {every} crop {cx},{cy},{cw},{ch}{' follow' if follow else ''}", fill=(220, 220, 220, 255))
    prev = None
    for i, k in enumerate(ks):
        r = rows[k]
        im = Image.open(d / f"t{k:05d}.png").convert("RGBA")
        sb = sbox(r)
        ox, oy = cx, cy
        if follow and sb:
            ox = max(0, min(640 - cw, (sb[0] + sb[2]) // 2 - cw // 2))
            oy = max(0, min(360 - ch, (sb[1] + sb[3]) // 2 - ch // 2))
        cell = im.crop((ox, oy, ox + cw, oy + ch))
        cd = ImageDraw.Draw(cell)
        v = r.get("view") or [0, 0]
        grounded = r.get("sy") is not None and abs(float(r["pos"][1]) - float(r["sy"])) <= 1.0
        ref = r.get("sy") if grounded else r.get("floor")
        if ref is not None and not r.get("wall"):
            fy = int(ref) - v[1] - oy + 1  # the first row under the footing: no drawn pixel may sit on it
            if 0 <= fy < ch:
                for xx in range(0, cw, 2):
                    cd.point((xx, fy), fill=(0, 255, 255, 255))
        if sb:
            for (px, py) in [(sb[0] - ox - 1, sb[1] - oy - 1), (sb[2] - ox, sb[3] - oy)]:
                if 0 <= px < cw and 0 <= py < ch:
                    cd.point((px, py), fill=(255, 255, 0, 255))
        col = i % wrap
        row = i // wrap
        x = 1 + col * (cw + 1)
        y = 14 + row * (ch + lab + 1)
        sheet.alpha_composite(cell, (x, y))
        ident = (r.get("clip"), r.get("fr"), r.get("tex"))
        changed = prev is None or ident != prev
        prev = ident
        br = str(r.get("br", ""))[:4]
        dr.text((x + 1, y + ch), f"{k} {br}", fill=(200, 200, 210, 255))
        dr.text((x + 1, y + ch + 9), f"{r.get('clip')}:{r.get('fr')}"[:max(6, cw // 6)], fill=(255, 230, 90, 255) if changed else (120, 120, 140, 255))
    out = Path(opt.get("out", str(d / f"strip_{t0}_{t1}.png")))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print(f"wrote {out} ({sheet.width}x{sheet.height}, {len(ks)} cells)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
