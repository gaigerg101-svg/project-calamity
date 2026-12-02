"""Overlay a pixelfx sheet on a Rimefang clip at its strike (beside the body, the way the game will show it).
python tools/r46a/fx_over.py <clip id> <fx records dir> <out.png> [--start=strike_on] [--every=2] [--n=8] [--scale=2] [--behind]"""
import json, sys
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]
cid, fxd, out = sys.argv[1], Path(sys.argv[2]), sys.argv[3]
opts = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[4:] if a.startswith("--"))
clip = json.loads((ROOT / f"assets/bosses/rimefang_r46/{cid}.json").read_text())
strip = Image.open(ROOT / f"assets/bosses/rimefang_r46/{cid}.png").convert("RGBA")
cw, ch = clip["cell"]
js = next(fxd.glob("*.json")); meta = json.loads(js.read_text()); sheet = Image.open(js.with_suffix(".png")).convert("RGBA")
fr = meta["frames"]; items = list(fr.values()) if isinstance(fr, dict) else fr
fxf = [sheet.crop((f["frame"]["x"], f["frame"]["y"], f["frame"]["x"] + f["frame"]["w"], f["frame"]["y"] + f["frame"]["h"])) for f in items]
piv = meta["meta"]["pixelfx"].get("pivot", [128, 146]); fps = meta["meta"]["pixelfx"].get("fps", 30)
pv = (int(piv["x"]), int(piv["y"])) if isinstance(piv, dict) else (int(piv[0]), int(piv[1]))
start = clip["events"][opts.get("start", "strike_on")]
holds = clip["holds"]; t0 = sum(holds[:start])
every, n, sc = int(opts.get("every", 2)), int(opts.get("n", 8)), int(opts.get("scale", 2))
seq = []
for i, h in enumerate(holds):
    seq += [i] * h
cells = []
for k in range(n):
    tick = t0 - 4 + k * every
    body = strip.crop((seq[min(tick, len(seq) - 1)] * cw, 0, seq[min(tick, len(seq) - 1)] * cw + cw, ch))
    cell = Image.new("RGBA", (cw, ch), (38, 46, 74, 255))
    fi = (tick - t0) * fps // 60
    fxi = fxf[fi] if 0 <= fi < len(fxf) else None
    if fxi is not None and "behind" in opts:
        cell.alpha_composite(fxi, (clip["anchor_x"] + int(opts.get("dx", 0)) - pv[0], clip["ground_y"] + int(opts.get("dy", 0)) - pv[1]))
    cell.alpha_composite(body)
    if fxi is not None and "behind" not in opts:
        cell.alpha_composite(fxi, (clip["anchor_x"] + int(opts.get("dx", 0)) - pv[0], clip["ground_y"] + int(opts.get("dy", 0)) - pv[1]))
    cells.append(cell.resize((cw * sc, ch * sc), Image.NEAREST))
sh = Image.new("RGB", (len(cells) * cw * sc, ch * sc))
for k, c in enumerate(cells):
    sh.paste(c, (k * cw * sc, 0))
sh.save(out); print(out, sh.size)
