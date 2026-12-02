#!/usr/bin/env python3
"""pick_sheet: proofs/r11b/pick_burst_acid.png, the lead's pick page for the enemy effects (rows: burst A/B/C, the code-drawn KEEP; acid
A/B/C, KEEP). Each pixelfx candidate (assets/wip/fx/<id>) is shown as 8 frames across its life, next to an enemy drawing at game scale,
on the hall's floor colour, then everything x3. KEEP rows are cropped from in-game stills (tools/enemies/enemy_stills.gd)."""
import json
from pathlib import Path
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parents[2]
BG, FLOOR = (28, 30, 41), (69, 74, 92)
CW, CH, N = 80, 60, 8
LUT = [round(255 * ((v / 255) * 12.92 if (v / 255) <= 0.0031308 else 1.055 * (v / 255) ** (1 / 2.4) - 0.055)) for v in range(256)]


def enemy_frame(eid):
    m = json.loads((ROOT / f"assets/enemies/{eid}/{eid}.json").read_text())
    sh = Image.open(ROOT / f"assets/enemies/{eid}/{eid}.png").convert("RGBA")
    w, h = m["cell"]
    return sh.crop((0, 0, w, h)), m["anchor"]


def fx_row(gid, enemy):
    js = json.loads((ROOT / f"assets/wip/fx/{gid}/{gid}.json").read_text())
    sh = Image.open(ROOT / f"assets/wip/fx/{gid}/{gid}.png").convert("RGBA")
    frames = sorted(js["frames"].values(), key=lambda f: (f["frame"]["y"], f["frame"]["x"])) if isinstance(js.get("frames"), dict) else js["frames"]
    pv = js.get("meta", {}).get("pixelfx", {}).get("pivot")
    if isinstance(pv, dict):
        pv = [pv.get("x", 0), pv.get("y", 0)]
    tiles = []
    hmax = 0
    for k in range(N):
        f = frames[min(len(frames) - 1, k * len(frames) // N)]["frame"]
        im = sh.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"]))
        b = im.getbbox()
        if b:
            hmax = max(hmax, b[3] - b[1])
        t = Image.new("RGBA", (CW, CH), BG + (255,))
        t.paste(Image.new("RGBA", (CW, 4), FLOOR + (255,)), (0, CH - 4))
        eimg, an = enemy
        t.alpha_composite(eimg, (8 - 0, CH - 4 - an[1]))  # the enemy at the left, feet on the floor
        px, py = (pv if pv else [f["w"] // 2, f["h"] - 4])
        t.alpha_composite(im, (CW // 2 + 8 - int(px), CH - 4 - int(py)))
        tiles.append(t)
    return tiles, hmax


def keep_row(eid, ticks, dx=0):
    d = ROOT / "proofs/r11b/stills"
    log = json.loads((d / f"{eid}_log.json").read_text())
    tiles = []
    for t in ticks[:N]:
        im = Image.open(d / f"{eid}_{t:03d}.png").convert("RGB").point(LUT * 3)
        r = log[str(t)]
        cx, cy = r["x"] + dx, r["y"]
        tiles.append(im.crop((int(cx - CW / 2), int(cy - CH + 4), int(cx + CW / 2), int(cy + 4))).convert("RGBA"))
    return tiles


hound = enemy_frame("bloat_hound")
miner = enemy_frame("gullet_miner")
rows = []
for gid in ["enemy_burst_a", "enemy_burst_b", "enemy_burst_c"]:
    t, h = fx_row(gid, hound)
    rows.append((f"{gid[-1].upper()} burst {gid} ({h} px tall)", t))
hl = json.loads((ROOT / "proofs/r11b/stills/bloat_hound_log.json").read_text())
dies = [int(k) for k in sorted(hl, key=int) if hl[k]["state"] == "die"]
rows.append(("KEEP burst: drawn in code (IchorBurst) + EnemyIchor shards", keep_row("bloat_hound", dies[:N])))
for gid in ["enemy_acid_a", "enemy_acid_b", "enemy_acid_c"]:
    t, h = fx_row(gid, miner)
    rows.append((f"{gid[-1].upper()} acid {gid} ({h} px tall)", t))
ml = json.loads((ROOT / "proofs/r11b/stills/gullet_miner_log.json").read_text())
ks = [int(k) for k in sorted(ml, key=int)]
rows.append(("KEEP acid: drawn in code (AcidGlob + AcidPuddle), around the miner after its spit", keep_row("gullet_miner", [k for k in ks if k >= 60][::4][:N], dx=-150)))
LAB = 14
out = Image.new("RGBA", (N * CW, len(rows) * (CH + LAB)), (10, 9, 18, 255))
dr = ImageDraw.Draw(out)
for r, (label, tiles) in enumerate(rows):
    y = r * (CH + LAB)
    dr.text((2, y + 1), label, fill=(248, 242, 224, 255))
    for i, t in enumerate(tiles):
        out.alpha_composite(t, (i * CW, y + LAB))
out = out.resize((out.width * 3, out.height * 3), Image.NEAREST)
out.save(ROOT / "proofs/r11b/pick_burst_acid.png")
print("proofs/r11b/pick_burst_acid.png", out.size)
