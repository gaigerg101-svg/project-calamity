#!/usr/bin/env python3
"""Capture a proof video of a scene driven by a Bridge tape (kickoff 10.5).

Godot's Movie Maker writes LOSSLESS PNG frames (not MJPEG, which smears pixels) at
640x360 with --fixed-fps 60, windowed (true headless cannot capture). Then:
  <out>.mp4   whole-number nearest upscale (default x3), 60 fps, H.264
  <out>.gif   whole-number nearest upscale (default x2), 30 fps, no dithering
  <out>_log.json  the Bridge per-frame state log
  <out>_filmstrip.png  via tools/filmstrip.py (key frames + hero trail)

Run:  python tools/capture.py --scene res://rooms/test/movement_lab.tscn \
        --tape tests/tapes/lab_tour.json --out proofs/p1_movement/lab_tour
"""
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from godot_slot import run_godot

ROOT = Path(__file__).resolve().parent.parent
GODOT = r"C:\Godot\Godot.exe"


def run(cmd: list[str], timeout: int = 900) -> None:
    print("+", " ".join(cmd[:6]), "..." if len(cmd) > 6 else "")
    r = subprocess.run(cmd, cwd=ROOT, timeout=timeout, capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout[-3000:], r.stderr[-3000:])
        raise SystemExit(f"command failed ({r.returncode}): {cmd[0]}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--scene", required=True)
    ap.add_argument("--tape", required=True, help="tape path relative to the project")
    ap.add_argument("--out", required=True, help="output path stem, e.g. proofs/p1_movement/lab_tour")
    ap.add_argument("--scale", type=int, default=3)
    ap.add_argument("--gif-scale", type=int, default=2)
    ap.add_argument("--gif-fps", type=int, default=30)
    ap.add_argument("--no-gif", action="store_true")
    ap.add_argument("--keep-frames", action="store_true")
    ap.add_argument("--extra", default="", help="extra user args passed after --")
    ap.add_argument("--timeout", type=float, default=900.0, help="hard limit in seconds for the Godot run; it and its children are killed when it expires")
    a = ap.parse_args()

    out = (ROOT / a.out).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="cap_"))
    frames = tmp / "f.png"
    log = out.with_name(out.name + "_log.json")
    tape_res = "res://" + Path(a.tape).as_posix()
    cmd = [GODOT, "--path", str(ROOT), "--write-movie", str(frames), "--fixed-fps", "60",
           "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", a.scene, "--",
           f"--tape={tape_res}", f"--log={log.as_posix()}", "--quit-after-tape"]
    if a.extra:
        cmd += a.extra.split()
    print("+", " ".join(cmd[:6]), "...")
    g = run_godot(cmd[1:], exe=cmd[0], timeout_s=a.timeout)  # THE one Godot slot, hard kill timeout (CLAUDE.md)
    if g.returncode != 0:
        print(g.stdout[-3000:])
        raise SystemExit(f"Godot capture failed ({g.returncode})" + (" - TIMEOUT, Godot was killed" if g.timed_out else ""))
    pngs = sorted(tmp.glob("f*.png"))
    if not pngs:
        raise SystemExit("no frames were written")
    print(f"{len(pngs)} frames")
    pattern = str(tmp / "f%08d.png")
    start = pngs[0].stem[1:]
    mp4 = out.with_suffix(".mp4")
    run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-framerate", "60", "-start_number", start,
         "-i", pattern, "-vf", f"scale=iw*{a.scale}:ih*{a.scale}:flags=neighbor",
         "-c:v", "libx264", "-preset", "slow", "-crf", "14", "-pix_fmt", "yuv420p", str(mp4)])
    if not a.no_gif:
        gif = out.with_suffix(".gif")
        vf = (f"fps={a.gif_fps},scale=iw*{a.gif_scale}:ih*{a.gif_scale}:flags=neighbor,split[x][y];"
              "[x]palettegen=max_colors=128:stats_mode=full[p];[y][p]paletteuse=dither=none")
        run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-framerate", "60", "-start_number", start,
             "-i", pattern, "-vf", vf, str(gif)])
    if (ROOT / "tools/filmstrip.py").exists() and log.exists():
        run([sys.executable, str(ROOT / "tools/filmstrip.py"), "--frames", str(tmp), "--log", str(log),
             "--out", str(out.with_name(out.name + "_filmstrip.png"))])
    if a.keep_frames:
        dest = out.with_name(out.name + "_frames")
        shutil.rmtree(dest, ignore_errors=True)
        shutil.copytree(tmp, dest)
    shutil.rmtree(tmp, ignore_errors=True)
    for p in sorted(out.parent.glob(out.name + "*")):
        print(f"  {p.relative_to(ROOT)}  {p.stat().st_size // 1024} KB" if p.is_file() else f"  {p.relative_to(ROOT)}/")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
