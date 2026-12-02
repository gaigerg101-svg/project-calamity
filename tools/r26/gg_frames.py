"""Run 26 (the lead): the GG frames, one set per build: every Trials room in game at the native 640x360, lights and props ON, four camera stops
(left, middle, right, door) + the shrine moment, the Chapel's pickup, the hero beside a light. Reviews read only these frames.

  python tools/r26/gg_frames.py --build=<name> [--root=<worktree>] [--rooms=yard,chapel] [--f2.<row>=0|1 ...] [--timeout=280]

Writes <root>/proofs/r26/gg_frames/<build>/<room>_<stop>.png + frames.json, and sheets/<room>.png (the four stops 2x2 at 2x, nearest:
the judge's sheet) + sheets/moments.png. Uses its own Godot slot (CALAMITY_GODOT_SLOT, default Local\\CalamityGodotR26Lead).
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
STOPS = ["left", "middle", "right", "door"]


def sheet(paths: list[Path], cols: int, scale: int = 2, gap: int = 8) -> Image.Image:
    ims = [Image.open(p).convert("RGB") for p in paths]
    w, h = ims[0].size
    rows = (len(ims) + cols - 1) // cols
    out = Image.new("RGB", (cols * w * scale + (cols - 1) * gap, rows * h * scale + (rows - 1) * gap), (0, 0, 0))
    for i, im in enumerate(ims):
        big = im.resize((w * scale, h * scale), Image.NEAREST)
        out.paste(big, ((i % cols) * (w * scale + gap), (i // cols) * (h * scale + gap)))
    return out


def make_sheets(d: Path) -> list[Path]:
    idx = json.loads((d / "frames.json").read_text())["frames"]
    rooms: list[str] = []
    for f in idx:
        if f["room"] not in rooms:
            rooms.append(f["room"])
    (d / "sheets").mkdir(exist_ok=True)
    made: list[Path] = []
    for r in rooms:
        ps = [d / f"{r}_{s}.png" for s in STOPS if (d / f"{r}_{s}.png").exists()]
        if ps:
            p = d / "sheets" / f"{r}.png"
            sheet(ps, 2).save(p)
            made.append(p)
    mom = [d / f["file"] for f in idx if f["stop"] not in STOPS]
    if mom:
        p = d / "sheets" / "moments.png"
        sheet(mom, 2).save(p)
        made.append(p)
    return made


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--build", required=True)
    ap.add_argument("--root", default=str(HERE.parent.parent))
    ap.add_argument("--rooms", default="")
    ap.add_argument("--timeout", type=int, default=280)
    ap.add_argument("--sheets-only", action="store_true")
    args, extra = ap.parse_known_args()
    root = Path(args.root).resolve()
    out = root / "proofs" / "r26" / "gg_frames" / args.build
    if not args.sheets_only:
        out.mkdir(parents=True, exist_ok=True)
        os.environ.setdefault("CALAMITY_GODOT_SLOT", "Local\\CalamityGodotR26Lead")
        os.environ.setdefault("CALAMITY_RUN_DIR", "r26")
        user = ["--out=" + out.as_posix()]
        if args.rooms:
            user.append("--rooms=" + args.rooms)
        user += [e for e in extra if e.startswith("--f2.")]
        cmd = [sys.executable, str(root / "tools" / "godot_slot.py"), "--timeout", str(args.timeout), "--", "--path", str(root),
               "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy", "res://tools/r26/gg_frames.tscn", "--"] + user
        res = subprocess.run(cmd, cwd=root, capture_output=True, text=True, errors="replace")
        log = res.stdout + res.stderr
        (out / "godot.log").write_text(log, encoding="utf-8")
        errs = [ln for ln in log.splitlines() if "SCRIPT ERROR" in ln]
        if "R26 GGFRAMES DONE" not in log:
            print("GG FRAMES FAIL (no DONE line); see", out / "godot.log")
            print("\n".join(log.splitlines()[-15:]))
            return 1
        if errs:
            print("GG FRAMES: SCRIPT ERRORs:", *errs[:5], sep="\n  ")
    made = make_sheets(out)
    n = len(json.loads((out / "frames.json").read_text())["frames"])
    print(f"GG FRAMES {args.build}: {n} frames, {len(made)} sheets -> {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
