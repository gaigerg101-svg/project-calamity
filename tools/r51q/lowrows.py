"""Run 51 lane Q: the floor guard's table (R51QFixes): for every Rimefang sheet the game draws, the lowest drawn row of every cell, so the guard never
reads a sheet's pixels at run time (Texture2D.get_image is a GPU read-back: 4-15 ms on a big sheet, tools/r51q/getimage_cost.tscn).
  python tools/r51q/lowrows.py            (writes game/bosses/snow/r51/r51_q_lowrows.json; run it again after any clip or strip changes:
                                          tests/r51_q_lowrows_test.gd fails on a stale or missing row)
Cells: a sheet's own JSON "cell" (the rig clips: one row or several), and for Run 45's strips (assets/bosses/rimefang_r45) the four cells its code uses
(224 x 200, the leap 256 x 192, the ball 160 x 160, the cling 160 x 224). Entry: {"res://<sheet>.png": {"w": W, "h": H, "<cw>x<ch>": [lowest row of
each cell, row-major, -1 = an empty cell]}}; alpha > 0 counts as drawn (sprite alpha is 0 or 255)."""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/bosses/snow/r51/r51_q_lowrows.json"
DIRS = ["rimefang_r45", "rimefang_r46", "rimefang_r47", "rimefang_r48m", "rimefang_r49", "rimefang_r50", "rimefang_r51"]
R45_CELLS = [(224, 200), (256, 192), (160, 160), (160, 224)]


def lowest_rows(im: Image.Image, cw: int, ch: int) -> list[int]:
    a = im.getchannel("A")
    cols = im.width // cw
    rows = im.height // ch
    out: list[int] = []
    for r in range(rows):
        for c in range(cols):
            box = a.crop((c * cw, r * ch, c * cw + cw, r * ch + ch)).getbbox()  # the box of non-zero alpha
            out.append(-1 if box is None else box[3] - 1)
    return out


def main() -> int:
    table: dict[str, dict] = {}
    for d in DIRS:
        folder = ROOT / "assets/bosses" / d
        if not folder.is_dir():
            continue
        for png in sorted(folder.rglob("*.png")):
            im = Image.open(png).convert("RGBA")
            cells: list[tuple[int, int]] = []
            js = png.with_suffix(".json")
            if js.exists():
                try:
                    cell = json.loads(js.read_text(encoding="utf-8")).get("cell")
                    if isinstance(cell, list) and len(cell) == 2:
                        cells.append((int(cell[0]), int(cell[1])))
                except (json.JSONDecodeError, ValueError):
                    pass
            if d == "rimefang_r45":
                cells += [c for c in R45_CELLS if c not in cells]
            if not cells:
                continue
            res = "res://" + png.relative_to(ROOT).as_posix()
            e: dict = {"w": im.width, "h": im.height}
            for cw, ch in cells:
                if cw <= 0 or ch <= 0 or im.width < cw or im.height < ch:
                    continue
                e[f"{cw}x{ch}"] = lowest_rows(im, cw, ch)
            if len(e) > 2:
                table[res] = e
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(table, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(table)} sheets, {OUT.stat().st_size} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
