#!/usr/bin/env python3
"""Run 20 lane A: Desire's hit flash and sparks, per tick, in each of its three forms.

  python tools/r20/feel_hits.py [--cps=1,2,3] [--label=now] [--extra="--f2.x=off"]

Runs tools/r20/feel_hits.tscn under Movie Maker for each checkpoint (through godot_slot, 5-min cap), then writes
proofs/r20/feel/hits_<label>_cp<N>.png: for every landed hit, the ticks -1..+6 around it, a 200x170 crop around Desire at 3x.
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
OUT = ROOT / "proofs" / "r20" / "feel"


def main() -> int:
    from PIL import Image, ImageDraw
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    cps = [int(c) for c in args.get("cps", "1,2,3").split(",")]
    label = args.get("label", "now")
    for cp in cps:
        tmp = Path(tempfile.mkdtemp(prefix="hits_"))
        cmd = ["--path", str(ROOT), "--write-movie", str(tmp / "f.png"), "--fixed-fps", "60", "--resolution", "640x360", "--windowed",
               "--audio-driver", "Dummy", "res://tools/r20/feel_hits.tscn", "--", f"--cp={cp}"] + args.get("extra", "").split()
        g = run_godot(cmd, exe=GODOT, timeout_s=290)
        frames = sorted(tmp.glob("f*.png"))
        print("cp", cp, "rc", g.returncode, "frames", len(frames))
        log = OUT / f"hits_cp{cp}.json"
        if not log.exists() or not frames:
            print(g.stdout[-2000:])
            continue
        d = json.loads(log.read_text(encoding="utf-8"))
        rows = {r["frame"]: r for r in d["rows"]}
        hits = d["hits"]
        cw, ch, s = 200, 170, 3
        sheet = Image.new("RGB", (8 * (cw * s + 4) + 4, max(1, len(hits)) * (ch * s + 18) + 4), (12, 12, 16))
        dr = ImageDraw.Draw(sheet)
        for i, h in enumerate(hits):
            sx, sy = h["screen"]
            for j, off in enumerate(range(-1, 7)):
                fi = h["frame"] + off
                if fi < 0 or fi >= len(frames):
                    continue
                r = rows.get(fi, None)
                cx, cy = (r["d"] if r else (sx, sy))
                box = (int(cx) - cw // 2, int(cy) - ch + 30, int(cx) + cw // 2, int(cy) + 30)
                im = Image.open(frames[fi]).convert("RGB").crop(box).resize((cw * s, ch * s), Image.NEAREST)
                x, y = 4 + j * (cw * s + 4), 4 + i * (ch * s + 18)
                sheet.paste(im, (x, y + 14))
                dr.text((x + 2, y), f"hit {i} t{off:+d} dmg {h['dmg']}", fill=(230, 230, 230))
        out = OUT / f"hits_{label}_cp{cp}.png"
        sheet.save(out)
        print("sheet", out.relative_to(ROOT), len(hits), "hits")
        shutil.rmtree(tmp, ignore_errors=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
