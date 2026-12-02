#!/usr/bin/env python3
"""Run 20 lane A: the feel strips, before (the R20 FEEL rows OFF = Run 19) and after (ON), 12 fps contact sheets per segment.

  python tools/r20/feel_strips.py [--only=before|after] [--timeout=280]

Runs tools/r20/feel_strip.tscn under Movie Maker (640x360, --fixed-fps 60, through godot_slot), keeps the PNG frames in
proofs/r20/feel/frames_<label>/, then writes proofs/r20/feel/sheet_<segment>.png: every 5th frame (12 fps) of the segment, a crop
around the view's middle at 3x, the before row above the after row. No video is written.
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
OFF_ROWS = ["r20a_hurt_iframes", "r20a_hurt_control", "r20a_cam_carry", "r20a_swing_swap_now", "r20a_dash_rim", "r20a_land_dip", "r20a_hurt_flash", "r20a_keep_dash"]
WIDE = {"run_turn_stop", "fall_off_ledge"}  # camera segments: the whole view at 1x with the view's middle marked (the lead reads)
CROP = (220, 90, 420, 330)  # x0, y0, x1, y1 of the 640x360 view: the hero sits around the middle (the camera leads him 20-48 px)
SCALE = 3
STEP = 5


def capture(label: str, timeout: float) -> Path:
    tmp = Path(tempfile.mkdtemp(prefix="feel_"))
    args = ["--path", str(ROOT), "--write-movie", str(tmp / "f.png"), "--fixed-fps", "60", "--resolution", "640x360", "--windowed",
            "--audio-driver", "Dummy", "res://tools/r20/feel_strip.tscn", "--", f"--label={label}"]
    if label == "before":
        args += [f"--f2.{r}=off" for r in OFF_ROWS]
    g = run_godot(args, exe=GODOT, timeout_s=timeout)
    dest = OUT / f"frames_{label}"
    shutil.rmtree(dest, ignore_errors=True)
    shutil.copytree(tmp, dest)
    shutil.rmtree(tmp, ignore_errors=True)
    print(label, "rc", g.returncode, "frames", len(list(dest.glob("*.png"))))
    return dest


def sheets() -> None:
    from PIL import Image, ImageDraw
    data = {}
    for label in ("before", "after"):
        p = OUT / f"strip_{label}.json"
        if not p.exists():
            print("missing", p)
            return
        data[label] = json.loads(p.read_text(encoding="utf-8"))
    names = [s["name"] for s in data["after"]["segments"]]
    for name in names:
        crop, sc = ((0, 0, 640, 360), 1) if name in WIDE else (CROP, SCALE)
        w, h = (crop[2] - crop[0]) * sc, (crop[3] - crop[1]) * sc
        rows = []
        for label in ("before", "after"):
            seg = next(s for s in data[label]["segments"] if s["name"] == name)
            frames = sorted((OUT / f"frames_{label}").glob("f*.png"))
            picks = [frames[i] for i in range(seg["from"], min(seg["to"], len(frames)), STEP)]
            rows.append((label, picks))
        cols = max(len(r[1]) for r in rows)
        per = 8
        lines = sum((len(r[1]) + per - 1) // per for r in rows)
        sheet = Image.new("RGB", (per * w + (per + 1) * 4, lines * (h + 16) + 4), (12, 12, 16))
        d = ImageDraw.Draw(sheet)
        y = 4
        for label, picks in rows:
            for k in range(0, len(picks), per):
                for j, fp in enumerate(picks[k:k + per]):
                    im = Image.open(fp).convert("RGB").crop(crop).resize((w, h), Image.NEAREST)
                    if name in WIDE:  # the view's middle: a short tick at the top and bottom edges
                        mid = ImageDraw.Draw(im)
                        mid.line([(320, 0), (320, 10)], fill=(255, 220, 0))
                        mid.line([(320, 349), (320, 359)], fill=(255, 220, 0))
                        mid.line([(0, 180), (10, 180)], fill=(255, 220, 0))
                        mid.line([(629, 180), (639, 180)], fill=(255, 220, 0))
                    x = 4 + j * (w + 4)
                    sheet.paste(im, (x, y + 12))
                    d.text((x + 2, y), f"{label} t{(k + j) * STEP}", fill=(220, 220, 220))
                y += h + 16
        out = OUT / f"sheet_{name}.png"
        sheet.save(out)
        print("sheet", out.relative_to(ROOT), sheet.size, cols)


def main() -> int:
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    only = args.get("only", "")
    t = float(args.get("timeout", "280"))
    OUT.mkdir(parents=True, exist_ok=True)
    for label in ("before", "after"):
        if only in ("", label):
            capture(label, t)
    sheets()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
