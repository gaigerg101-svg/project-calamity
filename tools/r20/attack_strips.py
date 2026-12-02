#!/usr/bin/env python3
"""Run 20 lane A: the hero's basic attacks per tick (GG live 11:05). Runs tools/r20/attack_strip.tscn under Movie Maker (through godot_slot,
5-min cap), keeps the frames in proofs/r20/attacks/frames_<label>/ (not committed), and writes proofs/r20/attacks/<label>_<segment>.png:
EVERY tick of the segment, a crop round the hero (the strip's camera keeps him in the middle) at 3x, labelled with the body drawing, the
move tick, S = the sword layer shown, H = the hitbox live.

  python tools/r20/attack_strips.py --label=before [--extra="--f2.x=off"] [--no-capture]
"""
from __future__ import annotations

import json
import shutil
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402

GODOT = r"C:\Godot\Godot.exe"
OUT = ROOT / "proofs" / "r20" / "attacks"


def main() -> int:
    from PIL import Image, ImageDraw
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    label = args.get("label", "now")
    OUT.mkdir(parents=True, exist_ok=True)
    if "--no-capture" not in sys.argv:
        tmp = Path(tempfile.mkdtemp(prefix="atk_"))
        cmd = ["--path", str(ROOT), "--write-movie", str(tmp / "f.png"), "--fixed-fps", "60", "--resolution", "640x360", "--windowed",
               "--audio-driver", "Dummy", "res://tools/r20/attack_strip.tscn", "--", f"--label={label}"] + args.get("extra", "").split()
        g = run_godot(cmd, exe=GODOT, timeout_s=290)
        dest = OUT / f"frames_{label}"
        shutil.rmtree(dest, ignore_errors=True)
        shutil.copytree(tmp, dest)
        shutil.rmtree(tmp, ignore_errors=True)
        print("rc", g.returncode)
    log = json.loads((OUT / f"log_{label}.json").read_text(encoding="utf-8"))
    frames = sorted((OUT / f"frames_{label}").glob("f*.png"))
    rows = {r["f"]: r for r in log["rows"]}
    off = int(args.get("offset", "1"))  # movie frame index = physics frame - offset
    S, CW, CH = 3, 120, 100
    box = (320 - CW // 2, 180 - 60, 320 + CW // 2, 180 - 60 + CH)
    for seg in log["segments"]:
        ticks = list(range(seg["from"], seg["to"]))
        per = 12
        lines = (len(ticks) + per - 1) // per
        img = Image.new("RGB", (per * (CW * S + 3) + 3, lines * (CH * S + 30) + 3), (12, 12, 16))
        dr = ImageDraw.Draw(img)
        for k, f in enumerate(ticks):
            fi = f - off
            if fi < 0 or fi >= len(frames):
                continue
            r = rows.get(f, {})
            crop = Image.open(frames[fi]).convert("RGB").crop(box).resize((CW * S, CH * S), Image.NEAREST)
            x = 3 + (k % per) * (CW * S + 3)
            y = 3 + (k // per) * (CH * S + 30)
            img.paste(crop, (x, y + 28))
            dr.text((x + 2, y), f"t{k} {r.get('anim', '')}:{r.get('fr', '')}", fill=(230, 230, 230))
            dr.text((x + 2, y + 13), f"{str(r.get('move', ''))[:20]} m{r.get('mf', '')} {'S' if r.get('sword') else '-'}{'H' if r.get('hit') else ''}", fill=(170, 200, 230))
        img.save(OUT / f"{label}_{seg['name']}.png")
        print("sheet", f"{label}_{seg['name']}.png", len(ticks))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
