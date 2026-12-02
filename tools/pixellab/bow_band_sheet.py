#!/usr/bin/env python3
"""Run 09 aim bands: one 3x contact sheet, a row per band (up, up-forward, forward, down-forward, down), standing then air,
columns aim / half / full / release / follow, every drawing with the bow and arrow layers on (bow_clip.composite).
    python -I tools/pixellab/bow_band_sheet.py   -> assets/wip/ranger_r9/sheet_bands.png
"""
from __future__ import annotations
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
import bow_clip as BC  # noqa: E402
from weapon_tier_sheet import font  # noqa: E402

ROWS = [("UP", "bow_draw_up", "bow_loose_up"), ("UP air", "bow_draw_up_air", "bow_loose_up"),
        ("UP-FWD", "bow_draw_upfwd", "bow_loose_upfwd"), ("UP-FWD air", "bow_draw_upfwd_air", "bow_loose_upfwd"),
        ("FWD", "bow_draw", "bow_loose"), ("FWD run", "bow_draw_run", "bow_loose_run"), ("FWD air", "bow_draw_air", "bow_loose_air"),
        ("DOWN-FWD", "bow_draw_downfwd", "bow_loose_downfwd"), ("DOWN-FWD air", "bow_draw_downfwd_air", "bow_loose_downfwd"),
        ("DOWN (air)", "bow_draw_down", "bow_loose_down")]


def cells(clip: str) -> list[tuple[dict, np.ndarray]]:
    meta = json.loads((ROOT / "data" / "anim" / "hero_pl" / f"{clip}.json").read_text(encoding="utf-8"))
    strip = np.array(Image.open(ROOT / "assets" / "approved" / "hero_pl" / f"{clip}.png").convert("RGBA"))
    w, h = meta["cell"]
    return [(k, strip[:h, i * w:(i + 1) * w]) for i, k in enumerate(meta["bow"])]


def main() -> int:
    sheets = {}
    for d in [0] + BC.DRAWS:
        sheets[BC.state_name(d)] = np.array(Image.open(ROOT / "assets" / "approved" / "hero_pl" / "bow" / f"bow_{BC.state_name(d)}.png").convert("RGBA"))
    arrow = np.array(Image.open(ROOT / "assets" / "approved" / "hero_pl" / "bow" / "arrow.png").convert("RGBA"))
    f = font()
    rows = []
    for lab, dc, lc in ROWS:
        r = []
        for k, body in cells(dc) + cells(lc)[1:3]:
            key = dict(k)
            key["fist_px"] = []
            a = BC.composite(body, key, sheets, arrow)
            im = Image.fromarray(a, "RGBA")
            bg = Image.new("RGBA", im.size, (46, 33, 77, 255)); bg.alpha_composite(im)
            r.append((f"{k['name']} {k['state']}" + (f" gap {k['nock_gap']}" if k.get("nock_gap") is not None else ""), bg.resize((im.width * 3, im.height * 3), Image.NEAREST)))
        rows.append((lab, r))
    cw, ch = rows[0][1][0][1].size
    W = 150 + 5 * (cw + 8)
    H = len(rows) * (ch + 24) + 10
    sh = Image.new("RGBA", (W, H), (18, 16, 26, 255)); d = ImageDraw.Draw(sh)
    y = 6
    for lab, r in rows:
        d.text((8, y + ch // 2), lab, fill=(255, 230, 140, 255), font=f)
        x = 150
        for t, im in r:
            sh.paste(im, (x, y)); d.text((x + 4, y + ch + 2), t, fill=(220, 220, 235, 255), font=f); x += cw + 8
        y += ch + 24
    sh.save(ROOT / "assets" / "wip" / "ranger_r9" / "sheet_bands.png")
    print("ok", sh.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
