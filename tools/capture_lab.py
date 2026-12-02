#!/usr/bin/env python3
"""Capture every movement-lab tape (tests/tapes/lab/*.json) and stitch a tour.

Per tape: proofs/p1_movement/<name>.mp4/.gif/_filmstrip.png/_log.json (tools/capture.py).
Tour:     proofs/p1_movement/lab_tour.mp4 (x3, 60 fps) and lab_tour.gif (x1, 30 fps),
          built from the lossless frames of all tapes in order.

Run:  python tools/capture_lab.py [--only 03_climb,08_pogo] [--no-tour]
"""
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "proofs/p1_movement"


def menu_strip(video: Path, log: Path, out: Path, every: int = 30, cols: int = 5) -> int:
    """A filmstrip of a capture that PAUSES (the playtest menu), built from video frames, not log rows.

    Bridge writes no rows while the game is paused, so tools/filmstrip.py (rows mapped to frames by count) mislabels such
    a capture. Here every `every`-th video frame (60 fps, x3 -> back to 640x360 with nearest) is labelled with its frame
    number (= the menu's tape frame, which counts paused frames) and the menu state from the log's "menu" events.
    """
    import json
    from PIL import Image, ImageDraw

    events = [e for e in json.loads(log.read_text(encoding="utf-8")).get("events", []) if e.get("kind") == "menu"]
    tmp = Path(tempfile.mkdtemp(prefix="mstrip_"))
    subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(video), "-vf",
                    f"select='not(mod(n\\,{every}))',scale=iw/3:ih/3:flags=neighbor", "-fps_mode", "vfr",
                    str(tmp / "m%04d.png")], check=True)
    frames = sorted(tmp.glob("m*.png"))
    if not frames:
        return 1
    w, h = Image.open(frames[0]).size
    rows = (len(frames) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * w, rows * (h + 14)), (12, 10, 18))
    d = ImageDraw.Draw(sheet)
    for i, p in enumerate(frames):
        f = i * every
        state = "lab (menu closed)"
        for e in events:
            if int(e["tf"]) <= f:
                state = (f"{e['tab']} > {e['row']}" if e["open"] else "lab (menu closed)") + \
                        (f"  [{e['warning']}]" if e.get("warning") else "")
        x, y = (i % cols) * w, (i // cols) * (h + 14)
        sheet.paste(Image.open(p).convert("RGB"), (x, y + 14))
        d.text((x + 3, y + 1), f"f{f}  {state}", fill=(240, 228, 200))
    sheet.save(out)
    shutil.rmtree(tmp, ignore_errors=True)
    print(f"menu strip: {len(frames)} cells -> {out}")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--menu-strip", default="", help="proof stem of a menu capture (stem.mp4 + stem_log.json) -> stem_filmstrip.png")
    ap.add_argument("--only", default="")
    ap.add_argument("--no-tour", action="store_true")
    ap.add_argument("--out-dir", default="proofs/p1_movement")
    ap.add_argument("--tour-name", default="lab_tour")
    ap.add_argument("--gif-scale", type=int, default=1)
    a = ap.parse_args()
    if a.menu_strip:
        stem = ROOT / a.menu_strip
        return menu_strip(stem.with_suffix(".mp4"), stem.with_name(stem.name + "_log.json"),
                          stem.with_name(stem.name + "_filmstrip.png"))
    global OUT
    OUT = ROOT / a.out_dir
    tapes = sorted((ROOT / "tests/tapes/lab").glob("*.json"))
    if a.only:
        keep = set(a.only.split(","))
        tapes = [t for t in tapes if t.stem in keep]
    OUT.mkdir(parents=True, exist_ok=True)
    tour = Path(tempfile.mkdtemp(prefix="tour_"))
    n = 0
    for t in tapes:
        stem = OUT / t.stem
        subprocess.run([sys.executable, str(ROOT / "tools/capture.py"), "--scene", "res://rooms/test/movement_lab.tscn",
                        "--tape", t.relative_to(ROOT).as_posix(), "--out", stem.relative_to(ROOT).as_posix(),
                        "--keep-frames"], cwd=ROOT, check=True)
        frames_dir = stem.with_name(stem.name + "_frames")
        for p in sorted(frames_dir.glob("f*.png")):
            shutil.copy(p, tour / f"t{n:06d}.png")
            n += 1
        shutil.rmtree(frames_dir, ignore_errors=True)
    if not a.no_tour and n:
        pat = str(tour / "t%06d.png")
        subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-framerate", "60", "-i", pat,
                        "-vf", "scale=iw*3:ih*3:flags=neighbor", "-c:v", "libx264", "-preset", "slow", "-crf", "14",
                        "-pix_fmt", "yuv420p", str(OUT / f"{a.tour_name}.mp4")], check=True)
        vf = (f"fps=30,scale=iw*{a.gif_scale}:ih*{a.gif_scale}:flags=neighbor,split[x][y];"
              "[x]palettegen=max_colors=96:stats_mode=full[p];[y][p]paletteuse=dither=none")
        subprocess.run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-framerate", "60", "-i", pat,
                        "-vf", vf, str(OUT / f"{a.tour_name}.gif")], check=True)
        print(f"tour: {n} frames ({n / 60:.1f} s)")
    shutil.rmtree(tour, ignore_errors=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
