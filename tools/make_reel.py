#!/usr/bin/env python3
"""make_reel: capture several (scene, tape) segments at ONE commit and join them into one GIF for GG (Night 02).

Captures run in their own worktree (default ../calamity-demo-3-cap) checked out at --sha, never in the working tree
(lanes have WIP there) and never in ../calamity-demo-3-ci (the Stop hook resets and cleans it on every stop).
Every Godot run goes through tools/capture.py -> godot_slot (one slot, hard kill timeout).

  python tools/make_reel.py --sha <commit> --segments reel.json --out proofs/n2/final/reel
  reel.json: [{"scene": "res://rooms/...tscn", "tape": "tests/tapes/....json", "label": "Golem to the plea"}, ...]
  A segment may add "extra": "--dash_fx=2" (user args passed after -- to the game, Run 03).
  Tapes that are not in the commit are copied from the main tree into the capture worktree.
Writes <out>.gif (640x360 at 30 fps, one label strip per segment), <out>.mp4 (x2 nearest) and <out>_segments.txt.
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FONT = "C\\:/Windows/Fonts/consola.ttf"


def run(cmd: list[str], cwd: Path | None = None, timeout: int = 1800) -> subprocess.CompletedProcess:
    print("+", " ".join(str(c) for c in cmd[:8]), "...", flush=True)
    return subprocess.run(cmd, cwd=cwd, timeout=timeout, text=True, capture_output=True)


def ensure_worktree(cap: Path, sha: str) -> None:
    if not (cap / ".git").exists():
        r = run(["git", "-C", str(ROOT), "worktree", "add", "--detach", str(cap), sha])
        if r.returncode != 0:
            raise SystemExit(r.stderr)
    else:
        r = run(["git", "-C", str(cap), "checkout", "--detach", "--force", sha])
        if r.returncode != 0:
            raise SystemExit(r.stderr)
    r = run([sys.executable, str(cap / "tools/godot_slot.py"), "--timeout", "800", "--", "--headless", "--path", str(cap),
             "--import"], timeout=900)
    print(r.stdout[-400:])


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sha", required=True)
    ap.add_argument("--segments", required=True)
    ap.add_argument("--out", required=True, help="output stem relative to the main tree, e.g. proofs/n2/final/reel")
    ap.add_argument("--cap", default=str(ROOT.parent / "calamity-demo-3-cap"))
    ap.add_argument("--fps", type=int, default=20, help="reel frame rate (GIF size)")
    ap.add_argument("--timeout", type=int, default=420, help="per-capture Godot hard limit (s)")
    ap.add_argument("--skip-import", action="store_true")
    ap.add_argument("--reuse", action="store_true", help="keep segment captures already in the worktree (relabel/rejoin)")
    a = ap.parse_args()
    cap = Path(a.cap)
    segs = json.loads((ROOT / a.segments).read_text(encoding="utf-8"))
    if not a.skip_import:
        ensure_worktree(cap, a.sha)
    work = cap / "proofs" / "_reel"
    if not a.reuse:
        shutil.rmtree(work, ignore_errors=True)
    work.mkdir(parents=True, exist_ok=True)
    clips: list[Path] = []
    lines: list[str] = []
    for i, s in enumerate(segs):
        tape = Path(s["tape"])
        if not (cap / tape).exists():
            (cap / tape).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / tape, cap / tape)
        stem = work / f"seg{i:02d}"
        mp4 = stem.with_suffix(".mp4")
        if a.reuse and mp4.exists():
            r = subprocess.CompletedProcess([], 0, "", "")
        else:
            r = run([sys.executable, "tools/capture.py", "--scene", s["scene"], "--tape", tape.as_posix(),
                     "--out", stem.relative_to(cap).as_posix(), "--scale", "1", "--no-gif", "--timeout", str(a.timeout)]
                    + ([f"--extra={s['extra']}"] if s.get("extra") else []),
                    cwd=cap, timeout=a.timeout + 300)
        ok = r.returncode == 0 and mp4.exists()
        lines.append(f"{i:02d} {'OK ' if ok else 'FAIL'} {s['label']}  ({s['scene']}, {tape.as_posix()})")
        print(lines[-1], flush=True)
        if not ok:
            print(r.stdout[-1500:], r.stderr[-500:])
            continue
        label = s["label"].replace(":", "\\:").replace("'", "")
        lab = stem.with_name(stem.name + "_lab.mp4")
        vf = (f"fps={a.fps},drawtext=fontfile='{FONT}':text='{label}':x=4:y=h-13:fontsize=10:fontcolor=white"
              ":box=1:boxcolor=black@0.7:boxborderw=2")
        r2 = run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(mp4), "-vf", vf,
                  "-c:v", "libx264", "-crf", "12", "-pix_fmt", "yuv420p", str(lab)])
        if r2.returncode != 0:  # no font / drawtext: keep the clip without a label
            print("label failed:", r2.stderr[-300:])
            r2 = run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(mp4), "-vf", f"fps={a.fps}",
                      "-c:v", "libx264", "-crf", "12", "-pix_fmt", "yuv420p", str(lab)])
        clips.append(lab)
    if not clips:
        raise SystemExit("no segment was captured")
    lst = work / "list.txt"
    lst.write_text("".join(f"file '{c.as_posix()}'\n" for c in clips), encoding="utf-8")
    out = ROOT / a.out
    out.parent.mkdir(parents=True, exist_ok=True)
    joined = work / "joined.mp4"
    run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", str(lst),
         "-c:v", "libx264", "-crf", "14", "-pix_fmt", "yuv420p", str(joined)])
    run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(joined), "-vf",
         "scale=iw*2:ih*2:flags=neighbor", "-c:v", "libx264", "-crf", "16", "-pix_fmt", "yuv420p",
         str(out.with_suffix(".mp4"))])
    gif_vf = "split[x][y];[x]palettegen=max_colors=128:stats_mode=full[p];[y][p]paletteuse=dither=none"
    run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(joined), "-vf", gif_vf,
         str(out.with_suffix(".gif"))], timeout=3600)
    out.with_name(out.name + "_segments.txt").write_text(f"commit {a.sha}\n" + "\n".join(lines) + "\n", encoding="utf-8")
    for p in (out.with_suffix(".gif"), out.with_suffix(".mp4")):
        if p.exists():
            print(f"{p.relative_to(ROOT)}  {p.stat().st_size // 1024} KB")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
