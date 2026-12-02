#!/usr/bin/env python3
"""Run 14 lane A: the critic's stills of the finale's three spaces, from the game as it is NOW, stamped with the git hash.
  python tools/r14/capture_a.py --out proofs/r14/a/stills
Three short windowed Godot runs through the one slot (Movie Maker, lossless frames, about 10 s of game time each). Writes 9 stills at native size
(<space>_<n>_<what>_<hash>.png), each with hero and Desire in frame, and one 3x contact sheet (sheet_<hash>.png). No video is kept.
  --deltas  also prints the fall's per-frame scroll steps (the smoothness proof) and writes consecutive frames to <out>/fall_smooth/.
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from godot_slot import run_godot  # noqa: E402

GODOT = r"C:\Godot\Godot.exe"
SCENE = "res://rooms/finale/finale.tscn"
SHOTS = {
    "chamber": [(120, "start"), (320, "mid_cracks"), (392, "late_cracks"), (450, "last_gift"), (476, "breach_burst"), (530, "breach_beam_no_desire")],
    "ledge": [(110, "arrive"), (330, "mid_storm"), (540, "late")],
    "fall": [(120, "top"), (340, "middle"), (630, "ground")],
}


def capture(space: str, tmp: Path) -> list[Path]:
    frames = tmp / space / "f.png"
    frames.parent.mkdir(parents=True)
    log = tmp / f"{space}_log.json"
    cmd = ["--path", str(ROOT), "--write-movie", str(frames), "--fixed-fps", "60", "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy",
           SCENE, "--", f"--tape=res://tools/r14/tapes/{space}.json", f"--log={log.as_posix()}", "--quit-after-tape"]
    g = run_godot(cmd, exe=GODOT, timeout_s=150)
    pngs = sorted(frames.parent.glob("f*.png"))
    if g.returncode != 0 or not pngs:
        print(g.stdout[-2500:])
        raise SystemExit(f"capture of {space} failed ({g.returncode})")
    return pngs


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--deltas", action="store_true")
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    out = Path(a.out)
    if not out.is_absolute():
        out = ROOT / out
    out.mkdir(parents=True, exist_ok=True)
    h = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    dirty = subprocess.run(["git", "status", "--porcelain", "--untracked-files=no"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    stamp = h + ("-dirty" if dirty else "")
    tmp = Path(tempfile.mkdtemp(prefix="r14a_"))
    stills: list[tuple[str, Image.Image]] = []
    try:
        for space, shots in SHOTS.items():
            if a.only and space != a.only:
                continue
            pngs = capture(space, tmp)
            for i, (f, what) in enumerate(shots, 1):
                src = pngs[min(f, len(pngs) - 1)]
                name = f"{space}_{i}_{what}_{stamp}.png"
                im = Image.open(src).convert("RGB")
                im.save(out / name)
                stills.append((f"{space} {i} {what}  {stamp}", im))
                print("wrote", name)
            if space == "fall" and a.deltas:
                sm = out / "fall_smooth"
                shutil.rmtree(sm, ignore_errors=True)
                sm.mkdir()
                for f in range(200, 216):
                    shutil.copy(pngs[f], sm / f"frame_{f}_{stamp}.png")
                strip = Image.new("RGB", (16 * 164, 364), (40, 0, 40))
                for k, f in enumerate(range(200, 216)):
                    strip.paste(Image.open(pngs[f]).convert("RGB").crop((0, 0, 160, 360)), (k * 164, 2))
                strip.save(sm / f"strip_left160px_16_frames_{stamp}.png")
                # the proof in numbers: how far the near cliff (x 0..30, it moves 2 px per px of scroll) moved between consecutive frames
                import numpy as np
                lines = []
                prev = None
                for f in range(200, 232):
                    cur = np.array(Image.open(pngs[f]).convert("L").crop((0, 40, 30, 320)), dtype=np.int32)
                    if prev is not None:
                        best = min(range(0, 9), key=lambda sh: int(np.abs(cur[: 280 - sh] - prev[sh:]).sum()))
                        lines.append(f"frame {f}: near cliff moved {best} px = scroll step {best // 2} px")
                    prev = cur
                steps = [int(l.rsplit(" ", 2)[1]) for l in lines]
                lines.append(f"steps: {steps}")
                lines.append(f"mean {sum(steps) / len(steps):.3f} px a tick (target 1.6; Run 13 was 2.0); every step is 1 or 2 px: {all(x in (1, 2) for x in steps)}")
                (sm / "deltas.txt").write_text(chr(10).join(lines) + chr(10))
                print(chr(10).join(lines[-2:]))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    if stills:
        cols = 3
        rows = (len(stills) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * 1930, rows * 1100), (20, 16, 30))
        d = ImageDraw.Draw(sheet)
        for i, (label, im) in enumerate(stills):
            x, y = (i % cols) * 1930 + 5, (i // cols) * 1100 + 5
            sheet.paste(im.resize((1920, 1080), Image.NEAREST), (x, y))
            d.rectangle([x, y + 1080, x + 420, y + 1094], fill=(20, 16, 30))
            d.text((x + 4, y + 1081), label, fill=(240, 240, 240))
        sheet.save(out / f"sheet_{stamp}.png")
        print("wrote", f"sheet_{stamp}.png")
    print(json.dumps({"hash": stamp, "stills": len(stills)}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
