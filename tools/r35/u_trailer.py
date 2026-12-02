"""Run 35 lane U (reserve 1): cuts captures/trailer_draft_r35.mp4 from the takes in docs/goal35/trailer_shots.json and writes docs/goal35/TRAILER_SHOTS.md.

  python tools/r35/u_trailer.py [--shots docs/goal35/trailer_shots.json] [--out captures/trailer_draft_r35.mp4]

Each shot: {"file": take mp4 (relative to the repo), "ss": start second in the take, "t": seconds, "beat": the JUMP TO beat, "what": a few words} or
{"still": "png", "t": seconds, "what": ...} (a native 640x360 PNG shown x3 nearest). Video: hard cuts, 1920x1080 60 fps, a 0.6 s fade in and a 1.5 s fade out; no overlay, no text
that the game does not draw itself (the title still and the place-name banners are the game's own). Audio: the one track named in the file ("music"), from its start, faded in 2 s and
out 4 s; no other music. Takes were recorded with tools/record.ps1 (Movie Maker, 60 fps, nearest x3). Every take can be re-cut by editing the json and running this again.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--shots", default=str(ROOT / "docs/goal35/trailer_shots.json"))
    ap.add_argument("--out", default=str(ROOT / "captures/trailer_draft_r35.mp4"))
    a = ap.parse_args()
    spec = json.loads(Path(a.shots).read_text(encoding="utf-8"))
    shots = spec["shots"]
    music = ROOT / spec["music"]
    total = sum(float(s["t"]) for s in shots)
    cmd = ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error"]
    filt: list[str] = []
    for i, s in enumerate(shots):
        if "still" in s:
            cmd += ["-loop", "1", "-framerate", "60", "-t", str(s["t"]), "-i", str(ROOT / s["still"])]
        else:
            cmd += ["-ss", str(s["ss"]), "-t", str(s["t"]), "-i", str(ROOT / s["file"])]
        filt.append(f"[{i}:v]scale=1920:1080:flags=neighbor,setsar=1,fps=60,format=yuv420p[v{i}]")
    n = len(shots)
    filt.append("".join(f"[v{i}]" for i in range(n)) + f"concat=n={n}:v=1:a=0[vc]")
    filt.append(f"[vc]fade=t=in:st=0:d=0.6,fade=t=out:st={total - 1.5:.2f}:d=1.5[vout]")
    cmd += ["-i", str(music)]
    filt.append(f"[{n}:a]atrim=0:{total:.2f},afade=t=in:st=0:d=2,afade=t=out:st={total - 4:.2f}:d=4[aout]")
    cmd += ["-filter_complex", ";".join(filt), "-map", "[vout]", "-map", "[aout]", "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-shortest", a.out]
    print("ffmpeg:", total, "s,", n, "shots")
    subprocess.run(cmd, check=True)
    # the shot list for GG (re-cut by editing the json)
    lines = ["# Trailer draft, first cut (Run 35 lane U, reserve 1)", "",
             f"`captures/trailer_draft_r35.mp4` ({total:.0f} s, 1920x1080, 60 fps; git-ignored). Music: **{spec['music']}** from 0:00 (GG's own track already in the repo; the only audio). No text but the game's own title and place-name banners.",
             "Re-cut: edit `docs/goal35/trailer_shots.json` (take, start second, seconds) and run `python tools/r35/u_trailer.py`. Retake a beat: `powershell -File tools/record.ps1 <beat> <seconds> [route] [-Class sword|magic|bow]`.", "",
             "| # | start (s) | seconds | beat / take | what |", "|---|---|---|---|---|"]
    t0 = 0.0
    for i, s in enumerate(shots, 1):
        src = s.get("beat", "title") if "still" in s else f"{s['beat']} ({Path(s['file']).name}, from {s['ss']} s)"
        lines.append(f"| {i} | {t0:.1f} | {float(s['t']):.1f} | {src} | {s['what']} |")
        t0 += float(s["t"])
    lines += ["", "## Honest list"] + [f"- {x}" for x in spec.get("honest", [])]
    (ROOT / "docs/goal35/TRAILER_SHOTS.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("wrote", a.out, "and docs/goal35/TRAILER_SHOTS.md")
    return 0


if __name__ == "__main__":
    sys.exit(main())
