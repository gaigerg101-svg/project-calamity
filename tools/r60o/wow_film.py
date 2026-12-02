#!/usr/bin/env python3
"""Run 60 O (M7): film the waking (the spar's end -> Desire wakes -> the pick -> control) in game with STORY > R60 OPENING on|off.

  python tools/r60o/wow_film.py [--opening=on|off] [--every=5] [--secs=32] [--label=x]

A real window (640x360, --fixed-fps 60) through godot_slot (own user://); grabs every --every ticks into proofs/r60/o/wow_<label>/ ;
then a 1x contact sheet (8 columns, the tick under each) wow_<label>/sheet_NN.png. Capped at 5 minutes of wall time.
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_RUN_DIR", "r60")
os.environ.setdefault("CALAMITY_USER_TAG", "calamity-demo-3-r60o")
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR60O")
from godot_slot import run_godot  # noqa: E402


def main(argv: list[str]) -> int:
    a = dict(x[2:].split("=", 1) for x in argv if x.startswith("--") and "=" in x)
    label = a.get("label", a.get("opening", "on"))
    out = Path(a["outdir"]) if "outdir" in a else ROOT / "proofs" / "r60" / "o" / f"wow_{label}"  # R62T: --outdir=
    out.mkdir(parents=True, exist_ok=True)
    for p in out.glob("f*.png"):
        p.unlink()
    cmd = ["--path", str(ROOT), "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "--fixed-fps", "60", "--disable-vsync",
           "res://tools/r60o/wow_film.tscn", "--", f"--out={out.as_posix()}", f"--every={a.get('every', '5')}", f"--secs={a.get('secs', '32')}",
           f"--opening={a.get('opening', 'on')}"] + ([f"--room={a['room']}"] if "room" in a else [])         + [x for x in argv if x.startswith("--f2.")] + (["--person"] if a.get("person") == "1" else [])  # R62T: rows and a person who waits
    r = run_godot(cmd, timeout_s=290)
    (out / "stdout.txt").write_text(r.stdout[-100000:], encoding="utf-8")
    print("\n".join(ln for ln in r.stdout.splitlines() if ln.startswith("R60O_WOW") or "SCRIPT ERROR" in ln)[-4000:])
    from PIL import Image, ImageDraw
    fs = sorted(out.glob("f*.png"))
    per = 48
    for k in range(0, len(fs), per):
        chunk = fs[k:k + per]
        cols = 8
        rows = (len(chunk) + cols - 1) // cols
        sh = Image.new("RGB", (640 * cols, 376 * rows), (12, 12, 16))
        dr = ImageDraw.Draw(sh)
        for i, p in enumerate(chunk):
            x, y = (i % cols) * 640, (i // cols) * 376
            sh.paste(Image.open(p).convert("RGB"), (x, y + 16))
            dr.text((x + 4, y + 2), f"tick {int(p.stem[1:])}  ({int(p.stem[1:]) / 60:.1f} s)", fill=(255, 255, 255))
        sh.save(out / f"sheet_{k // per:02d}.jpg", quality=88)
    print("frames", len(fs), "->", out)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
