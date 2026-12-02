#!/usr/bin/env python3
"""Run 21 lane A (P2): the bow strips, one per band group (ground up, air bands, air forward): tools/r21/a_bow_strip.tscn under Movie Maker
(5-min cap, frames kept out of git in a temp folder), then per group one PNG: rows = Run 20 (OFF) and Run 21 (ON) per shot, a frame every
5 ticks (12 fps) for 36 ticks (0.6 s; the whole group <= 3 s), cropped 96x96 round him at 2x, labelled with the body clip:frame.

  python tools/r21/a_bow_strips.py [--no-capture]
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
OUT = ROOT / "proofs" / "r21" / "a_bow"
FR = Path(tempfile.gettempdir()) / "r21a_bow_frames"


def main() -> int:
    from PIL import Image, ImageDraw
    if "--no-capture" not in sys.argv:
        shutil.rmtree(FR, ignore_errors=True)
        FR.mkdir(parents=True)
        g = run_godot(["--path", str(ROOT), "--write-movie", str(FR / "f.png"), "--fixed-fps", "60", "--resolution", "640x360", "--windowed",
                       "--audio-driver", "Dummy", "res://tools/r21/a_bow_strip.tscn", "--"] + [a for a in sys.argv[1:] if a.startswith("--only=")],
                      exe=GODOT, timeout_s=290)
        print("rc", g.returncode)
    log = json.loads((OUT / "strip_log.json").read_text(encoding="utf-8"))
    frames = sorted(FR.glob("f*.png"))
    rows = {r[0]: r for r in log["rows"]}
    S, CW, CH, STEP, N = 2, 96, 96, 5, 8
    box = (320 - CW // 2, 180 - 66, 320 + CW // 2, 180 - 66 + CH)
    groups: dict[str, list] = {}
    for seg in log["segments"]:
        groups.setdefault(seg["name"].split("|")[0], []).append(seg)
    for gname, segs in groups.items():
        segs.sort(key=lambda s: (s["name"].split("|")[2:], s["name"].split("|")[1] != "off"))
        img = Image.new("RGB", (N * (CW * S + 2) + 150, len(segs) * (CH * S + 16) + 4), (12, 12, 16))
        dr = ImageDraw.Draw(img)
        for r, seg in enumerate(segs):
            y = 2 + r * (CH * S + 16)
            _, onoff, ctx, band = seg["name"].split("|")
            dr.text((4, y + 20), f"{'R21' if onoff == 'on' else 'R20'}\n{ctx} {band}", fill=(230, 230, 230) if onoff == "on" else (160, 160, 170))
            for k in range(N):
                f = seg["from"] + k * STEP
                fi = f - 1
                if fi < 0 or fi >= len(frames):
                    continue
                crop = Image.open(frames[fi]).convert("RGB").crop(box).resize((CW * S, CH * S), Image.NEAREST)
                x = 150 + k * (CW * S + 2)
                img.paste(crop, (x, y + 14))
                dr.text((x + 2, y), str(rows.get(f, [0, 0, ""])[2])[:24], fill=(170, 200, 230))
        img.save(OUT / f"strip_{gname}.png")
        print("strip", gname, len(segs), img.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
