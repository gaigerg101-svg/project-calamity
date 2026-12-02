#!/usr/bin/env python3
"""tell_sheet: one 3x sheet of every enemy in the Enemy Hall at game scale: a calm frame, its tell (4 frames across it) and the blow,
cropped around it from fresh in-game stills (tools/enemies/enemy_stills.gd, windowed, one Godot at a time through godot_slot).
    python -I tools/enemies/tell_sheet.py [--no-capture]      -> proofs/r11b/tells_ingame_x3.png
"""
import json
import subprocess
import sys
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "proofs/r11b/stills"
LUT = [round(255 * ((v / 255) * 12.92 if (v / 255) <= 0.0031308 else 1.055 * (v / 255) ** (1 / 2.4) - 0.055)) for v in range(256)]
# id, every, count, hero_x, enemy_x, extra args, crop w
RUNS = [
    ("warded_pilgrim", 3, 60, 330, 420, [], 110),
    ("bloat_hound", 2, 60, 300, 470, [], 100),
    ("gullet_miner", 3, 34, 300, 480, [], 100),
    ("gilt_duelist", 3, 40, 300, 400, [], 110),
    ("mote_swarm", 3, 70, 400, 470, [], 100),
    ("lens_warden", 4, 30, 300, 480, [], 110),
    ("ox_carrier", 4, 30, 300, 400, [], 130),
    ("hollow_acolyte", 4, 30, 300, 330, [], 100),
]
W_TILES = 7


def capture(eid, every, count, hx, ex, extra):
    cmd = [sys.executable, str(ROOT / "tools/godot_slot.py"), "--timeout", "150", "--", "--path", str(ROOT), "--resolution", "640x360",
           "--windowed", "--audio-driver", "Dummy", "res://tools/enemies/enemy_stills.tscn", "--",
           f"--enemy={eid}", f"--every={every}", f"--count={count}", f"--hero_x={hx}", f"--enemy_x={ex}"] + extra
    subprocess.run(cmd, cwd=ROOT, capture_output=True)


def main():
    if "--no-capture" not in sys.argv:
        for r in RUNS:
            capture(*r[:6])
    rows = []
    for eid, every, count, hx, ex, extra, cw in RUNS:
        log = json.loads((D / f"{eid}_log.json").read_text())
        ks = sorted(log, key=int)
        calm = [k for k in ks if log[k]["state"] in ("idle", "move")][:1]
        tell = [k for k in ks if log[k]["state"] == "tell"]
        tell = [tell[i * (len(tell) - 1) // 3] for i in range(4)] if len(tell) >= 4 else tell
        blow = [k for k in ks if log[k]["state"] == "attack"][:2]
        pick = (calm + tell + blow)[:W_TILES]
        tiles = []
        for k in pick:
            im = Image.open(D / f"{eid}_{int(k):03d}.png").convert("RGB").point(LUT * 3)
            r = log[k]
            cx, cy = (r["x"], r["y"]) if eid != "mote_swarm" else (hx, 300)
            t = im.crop((int(cx - cw / 2), int(cy - 64), int(cx + cw / 2), int(cy + 6)))
            dr = ImageDraw.Draw(t)
            dr.text((1, 1), f"{k} {r['state']}", fill=(248, 242, 224))
            tiles.append(t)
        rows.append((eid, tiles))
    tw = max(r[6] for r in RUNS)
    out = Image.new("RGB", (W_TILES * tw, len(rows) * 70), (10, 9, 18))
    for i, (eid, tiles) in enumerate(rows):
        x = 0
        for t in tiles:
            out.paste(t, (x, i * 70))
            x += tw
    out = out.resize((out.width * 3, out.height * 3), Image.NEAREST)
    out.save(ROOT / "proofs/r11b/tells_ingame_x3.png")
    print("proofs/r11b/tells_ingame_x3.png", out.size)


if __name__ == "__main__":
    main()
