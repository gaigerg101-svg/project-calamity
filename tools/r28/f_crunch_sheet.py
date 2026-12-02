"""Run 28 lane F: a 3x contact sheet of one crunch probe strip (tools/r28/f_crunch_probe.gd output).

    python tools/r28/f_crunch_sheet.py proofs/r28/f/crunch_before/<type>

Takes the last 4 frames before the measured contact (pre_*.png) and the first 24 after it (f_*.png), crops a 120x80 box around the
contact point (from log.json), scales 3x nearest, 7 columns, each cell labelled with its tick relative to contact and the hero/target
hit-stop left that frame. Writes sheet_3x.png in the same folder.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

CW, CH, S, COLS = 120, 80, 3, 7


def main(d: Path) -> None:
    log = json.loads((d / "log.json").read_text())
    hit = log["hits"][-1]
    rows = log["rows"]
    pre_rows = [r for r in rows if r["rel"] == -999][-4:]
    post_rows = [r for r in rows if r["rel"] != -999][:24]
    pre_files = sorted(d.glob("pre_*.png"))[-4:]
    post_files = sorted(d.glob("f_*.png"))[:24]
    cam = post_rows[0]["cam"]
    # contact in screen space: world contact minus the camera's screen centre, plus half the screen
    cx = int(round(hit["pos"][0] - cam[0] + 320))
    cy = int(round(hit["pos"][1] - cam[1] + 180))
    x0 = max(0, min(640 - CW, cx - CW // 2))
    y0 = max(0, min(360 - CH, cy - CH // 2 - 4))
    cells = list(zip(pre_files, [-len(pre_files) + i for i in range(len(pre_files))], pre_rows)) + list(zip(post_files, range(len(post_files)), post_rows))
    n = len(cells)
    rws = (n + COLS - 1) // COLS
    lab = 14
    sheet = Image.new("RGB", (COLS * CW * S, rws * (CH * S + lab)), (12, 10, 18))
    dr = ImageDraw.Draw(sheet)
    for i, (f, rel, r) in enumerate(cells):
        im = Image.open(f).convert("RGB").crop((x0, y0, x0 + CW, y0 + CH)).resize((CW * S, CH * S), Image.NEAREST)
        px, py = (i % COLS) * CW * S, (i // COLS) * (CH * S + lab)
        sheet.paste(im, (px, py + lab))
        dr.text((px + 4, py + 1), "t%+d  hero hs %d  target hs %d  shake %d" % (rel, r["hero_hs"], r["target_hs"], r["shake"][0]), fill=(230, 230, 230))
    sheet.save(d / "sheet_3x.png")
    print("sheet", d / "sheet_3x.png", n, "cells, crop", x0, y0)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
