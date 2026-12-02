"""Run 16 lane D, session 4: the hero against the finale's three spaces with the arena layers on and off (tools/r16d/perf_probe.tscn's stills).

  python tools/r16d/readable_sheet.py [--tag pass1]

Per space a row: the whole 640x360 frame at 1x (layers on, layers off) and a 128x96 crop round him at 4x (on, off). Also prints, per still, the
luminance of his body's pixels against the ring of pixels just round him (a rough contrast number). Writes proofs/r16/d/perf/sheet_readable[_<tag>].png.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "proofs" / "r16" / "d" / "perf"
CW, CH, SC = 128, 96, 4


def lum(p) -> float:
    return 0.2126 * p[0] + 0.7152 * p[1] + 0.0722 * p[2]


def main() -> int:
    tag = "_" + sys.argv[sys.argv.index("--tag") + 1] if "--tag" in sys.argv else ""
    head = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    rows = [r for r in json.loads((D / "perf.json").read_text(encoding="utf-8")) if "still" in r]
    spaces = []
    for r in rows:
        if r["space"] not in spaces:
            spaces.append(r["space"])
    sheet = Image.new("RGB", (640 * 2 + CW * SC * 2, len(spaces) * max(360, CH * SC) + 14), (20, 18, 28))
    dr = ImageDraw.Draw(sheet)
    rh = max(360, CH * SC)
    for r in rows:
        k = 0 if r["mode"] == "all_on" else 1
        y = spaces.index(r["space"]) * rh
        im = Image.open(D / r["still"]).convert("RGB")
        sheet.paste(im, (k * 640, y))
        x0 = min(max(int(round(r["hero_x"])) - CW // 2, 0), 640 - CW)
        y0 = min(max(int(round(r["hero_y"])) - CH + 24, 0), 360 - CH)
        c = im.crop((x0, y0, x0 + CW, y0 + CH))
        sheet.paste(c.resize((CW * SC, CH * SC), Image.NEAREST), (1280 + k * CW * SC, y))
        # the backdrop round him: the crop's border band (12 px), against the crop's middle (his body)
        px = c.load()
        edge = [lum(px[x, yy]) for x in range(CW) for yy in range(CH) if x < 12 or x >= CW - 12 or yy < 12]
        mid = [lum(px[x, yy]) for x in range(CW // 2 - 10, CW // 2 + 10) for yy in range(CH - 24 - 44, CH - 24)]
        note = "%s  layers %s  backdrop lum %.0f  body box lum %.0f (max %.0f)" % (r["space"], "ON" if k == 0 else "OFF", sum(edge) / len(edge), sum(mid) / len(mid), max(mid))
        print(note)
        dr.text((k * 640 + 4, y + 2), note, fill=(255, 230, 120))
    dr.text((2, sheet.size[1] - 12), "the hero in the finale's spaces, arena layers on / off: 1x frames, 4x crops; commit %s%s" % (head, tag), fill=(255, 230, 120))
    out = D / ("sheet_readable%s.png" % tag)
    sheet.save(out)
    print(out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
