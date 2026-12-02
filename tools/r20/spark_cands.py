#!/usr/bin/env python3
"""Run 20 lane A: three hit-spark candidates for the hero's blows on Desire, judged at 1x on its pale body.

  python tools/r20/spark_cands.py [--render]

--render: pixelfx game-export (tools/pixelfx/tools/game-export.mjs; alpha 0/255, palette snap, 5 aim angles) of each candidate into
assets/wip/fx/r20_spark_<L>/, then a 1 px ink outline round every opaque pixel (the dark outline that keeps it off a pale body).
Always: proofs/fx_pick/r20_spark/sheet.png: for each candidate (rows A, B, C, then K = the spark in the game now), frames 0..7 at 3x over
the three Desire forms (backgrounds cut from proofs/r20/feel/hits_before_cp1-3.png, tick -1 of the first hit) and the plain stage.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
PIXELFX = ROOT / "tools" / "pixelfx"
WIP = ROOT / "assets" / "wip" / "fx"
OUT = ROOT / "proofs" / "fx_pick" / "r20_spark"
PAL = ["#4e1030", "#9a1d3c", "#e8823a", "#f8f2e0"]  # ferrum_1, ferrum_2, umbra_3 (ember), white: crimson-warm, never gold (gold = parry)
SNAP = "ferrum_1,ferrum_2,umbra_3,white,ferrum_3,ferrum_4"
INK = (0x0B, 0x09, 0x12, 255)
ANGLES = "-90,-45,0,45,90"
CANDS = {
    "A": {"effect": "impacts/hit-spark", "opts": {"palette": PAL, "height": 0}, "angle_opt": "aim", "why": "lopsided cross flare, one long ray along the blow, a cone of chips"},
    "B": {"effect": "calamity/hit-impact", "opts": {"palette": PAL}, "angle_opt": "aim", "why": "the game's spark now, in the warm ramp with an ink outline"},
    "C": {"effect": "calamity/umbra-cut", "opts": {"palette": PAL, "radius": 14}, "angle_opt": "angle", "why": "one quick cut crescent with a flick of sparks: the wound itself"},
}
KEEP = ROOT / "assets" / "approved" / "fx" / "hit_impact"


def render(letter: str, c: dict) -> None:
    out = WIP / f"r20_spark_{letter}"
    out.mkdir(parents=True, exist_ok=True)
    cmd = ["node", "tools/game-export.mjs", c["effect"], "--name", f"r20_spark_{letter}", "--out", str(out), "--opts", json.dumps(c["opts"]),
           "--angles", ANGLES, "--angle-opt", c["angle_opt"], "--snap", SNAP, "--max", "160", "--fps", "30", "--tail-min", "6"]
    r = subprocess.run(cmd, cwd=PIXELFX, capture_output=True, text=True)
    print(letter, c["effect"], "rc", r.returncode, r.stderr.strip()[-300:])
    png = out / f"r20_spark_{letter}.png"
    meta = json.loads((out / f"r20_spark_{letter}.json").read_text(encoding="utf-8"))
    outline(png, meta)


def outline(png: Path, meta: dict) -> None:
    im = Image.open(png).convert("RGBA")
    px = im.load()
    for fr in meta["frames"]:
        f = fr["frame"]
        x0, y0, w, h = f["x"], f["y"], f["w"], f["h"]
        add = []
        for y in range(h):
            for x in range(w):
                if px[x0 + x, y0 + y][3]:
                    continue
                for ax, ay in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= ax < w and 0 <= ay < h and px[x0 + ax, y0 + ay][3] and px[x0 + ax, y0 + ay][:3] != INK[:3]:
                        add.append((x, y))
                        break
        for x, y in add:
            px[x0 + x, y0 + y] = INK
    im.save(png)


def frames_of(png: Path, js: Path, tag: str) -> tuple[list[Image.Image], list[int]]:
    meta = json.loads(js.read_text(encoding="utf-8"))
    im = Image.open(png).convert("RGBA")
    tags = {t["name"]: t for t in meta["meta"].get("frameTags", [])}
    t = tags.get(tag) or next(iter(tags.values()))
    fl = meta["frames"]
    out = []
    for i in range(t["from"], t["to"] + 1):
        f = fl[i]["frame"]
        out.append(im.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"])))
    pv = meta["meta"]["pixelfx"]["pivot"]
    return out, pv


def backgrounds() -> list[tuple[str, Image.Image, tuple[int, int]]]:
    bgs = []
    for cp, name in ((1, "tall"), (2, "crawl"), (3, "sky")):
        p = ROOT / "proofs" / "r20" / "feel" / f"hits_before_cp{cp}.png"
        if not p.exists():
            continue
        sh = Image.open(p).convert("RGBA")
        cell = sh.crop((4, 18, 4 + 600, 18 + 510)).resize((200, 170), Image.NEAREST)  # tick -1 of hit 0, back to 1x
        bgs.append((name, cell, (92, 84)))  # on its body (the crop is centred on it, its feet 30 px above the bottom)
    stage = Image.new("RGBA", (200, 170), (0x1B, 0x1F, 0x33, 255))
    ImageDraw.Draw(stage).rectangle((0, 130, 200, 170), fill=(0x2A, 0x2D, 0x40, 255))
    bgs.append(("plain", stage, (100, 100)))
    return bgs


def sheet() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    rows = []
    for letter in CANDS:
        d = WIP / f"r20_spark_{letter}"
        rows.append((letter, d / f"r20_spark_{letter}.png", d / f"r20_spark_{letter}.json", CANDS[letter]["effect"]))
    rows.append(("K", KEEP / "hit_impact.png", KEEP / "hit_impact.json", "calamity/hit-impact (now)"))
    bgs = backgrounds()
    S = 3
    cw, ch = 200 * S, 170 * S
    nf = 6
    W = len(bgs) * nf
    img = Image.new("RGB", (W * (cw // 2 + 2) + 4, len(rows) * (ch // 2 + 16) + 4), (12, 12, 16))
    dr = ImageDraw.Draw(img)
    for ri, (letter, png, js, eff) in enumerate(rows):
        if not png.exists():
            continue
        fr, pv = frames_of(png, js, "a315" if letter != "K" else "a315")
        for bi, (bname, bg, at) in enumerate(bgs):
            for k in range(nf):
                fi = min(k, len(fr) - 1)
                cell = bg.copy()
                cell.alpha_composite(fr[fi], (at[0] - pv[0], at[1] - pv[1]))
                big = cell.convert("RGB").resize((cw // 2, ch // 2), Image.NEAREST)  # 1.5x keeps the sheet readable; the 1x truth is the pixels
                x = 4 + (bi * nf + k) * (cw // 2 + 2)
                y = 4 + ri * (ch // 2 + 16)
                img.paste(big, (x, y + 14))
                dr.text((x + 2, y), f"{letter} {bname} f{fi}", fill=(230, 230, 230))
    img.save(OUT / "sheet.png")
    (OUT / "candidates.json").write_text(json.dumps({k: {"effect": v["effect"], "why": v["why"], "palette": PAL} for k, v in CANDS.items()}, indent=1), encoding="utf-8")
    print("sheet", (OUT / "sheet.png").relative_to(ROOT), img.size)


def main() -> int:
    if "--render" in sys.argv:
        for letter, c in CANDS.items():
            render(letter, c)
    sheet()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
