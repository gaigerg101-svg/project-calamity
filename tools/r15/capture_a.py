#!/usr/bin/env python3
"""Run 15 lane A: stills and the Palm Reach contact sheet, from the game as it is NOW, stamped with the git hash.
  python tools/r15/capture_a.py --out proofs/r15/a [--parry]
One windowed Godot run through the slot (Movie Maker, lossless frames). Writes:
  room_<hash>.png            the wide Chamber at the start (both in frame)
  reach_<n>_<what>_<hash>.png stills of her first Palm Reach: lean, glide, stop, palm, recovery
  reach_sheet_<hash>.png     every 2nd tick of that Palm Reach, cropped round the two of them, 3x
  reach_numbers_<hash>.json  ticks measured from the log: glide stop -> palm, her distance to him at the palm, what happened
--parry: the hero presses parry around the palm (the tick is read from a first run), to show the parry opening her.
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
LENGTH = 330


def tape(path: Path, parry_at: int) -> None:
    t = {"name": "r15a_reach", "length": LENGTH, "preset": "crisp", "finale_checkpoint": 1, "relics": ["line", "sigh"], "gear": [],
         "holds": {"move_right": [[10, 22]]}, "mouse": [[0, LENGTH, 300.0, -10.0]]}
    if parry_at > 0:
        t["holds"]["parry"] = [[parry_at, parry_at + 3]]
    path.write_text(json.dumps(t))


def capture(tmp: Path, tag: str, parry_at: int) -> tuple[list[Path], list[dict]]:
    frames = tmp / tag / "f.png"
    frames.parent.mkdir(parents=True)
    tp = ROOT / "tools" / "r15" / "tapes" / f"_cap_{tag}.json"
    tp.parent.mkdir(parents=True, exist_ok=True)
    tape(tp, parry_at)
    log = tmp / f"{tag}_log.json"
    cmd = ["--path", str(ROOT), "--write-movie", str(frames), "--fixed-fps", "60", "--resolution", "640x360", "--windowed", "--audio-driver", "Dummy",
           SCENE, "--", f"--tape=res://tools/r15/tapes/{tp.name}", f"--log={log.as_posix()}", "--quit-after-tape"]
    g = run_godot(cmd, exe=GODOT, timeout_s=300)
    tp.unlink(missing_ok=True)
    pngs = sorted(frames.parent.glob("f*.png"))
    if g.returncode != 0 or not pngs or not log.exists():
        print(g.stdout[-2500:])
        raise SystemExit(f"capture {tag} failed ({g.returncode})")
    rows = json.loads(log.read_text()).get("rows", [])
    return pngs, rows


def reach_span(rows: list[dict]) -> tuple[int, int]:
    """First and last row index of her first Palm Reach (state attack, atk reach), and the rows after it until she is idle again."""
    start = -1
    for i, r in enumerate(rows):
        d = r.get("Desire", {})
        if d.get("atk") == "reach" and d.get("state") == "attack":
            start = i
            break
    if start < 0:
        raise SystemExit("no Palm Reach in the log")
    end = start
    while end + 1 < len(rows) and rows[end + 1].get("Desire", {}).get("state") in ("attack", "open"):
        end += 1
    return start, end


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--parry", action="store_true")
    a = ap.parse_args()
    out = Path(a.out)
    if not out.is_absolute():
        out = ROOT / out
    out.mkdir(parents=True, exist_ok=True)
    h = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    dirty = subprocess.run(["git", "status", "--porcelain", "--untracked-files=no"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
    stamp = h + ("-dirty" if dirty else "")
    data = json.loads((ROOT / "data/bosses/desire.json").read_text(encoding="utf-8"))["attacks"]["reach"]
    su, ac, rc = int(data["startup_f"]), int(data["active_f"]), int(data["recovery_f"])
    tmp = Path(tempfile.mkdtemp(prefix="r15a_"))
    try:
        pngs, rows = capture(tmp, "plain", 0)
        s, e = reach_span(rows)
        tag = "plain"
        if a.parry:
            palm = s + su - 1
            pngs, rows = capture(tmp, "parry", palm - 4)
            s, e = reach_span(rows)
            tag = "parry"
        n = min(len(pngs), len(rows))
        Image.open(pngs[min(30, n - 1)]).convert("RGB").save(out / f"room_{stamp}.png")
        palm = s + su - 1  # the row where the runner shows its first active tick
        shots = [(s + 10, "lean"), (s + int(data.get("lean_f", 22)) + 12, "glide"), (palm - 3, "stopped"), (palm + 1, "palm"), (palm + ac + 20, "after")]
        for i, (f, what) in enumerate(shots, 1):
            Image.open(pngs[min(f, n - 1)]).convert("RGB").save(out / f"reach_{tag}_{i}_{what}_{stamp}.png")
        # numbers from the log
        hx = [r.get("Hero", {}).get("x", 0.0) for r in rows]
        dx = [r.get("Desire", {}).get("x", 0.0) for r in rows]
        moved = [abs(dx[i] - dx[i - 1]) for i in range(1, n)]
        stop = palm
        while stop > s and moved[stop - 1] < 0.5:
            stop -= 1
        hp0 = rows[s].get("Hero", {}).get("hp", 0)
        hp1 = rows[min(palm + ac + 2, n - 1)].get("Hero", {}).get("hp", 0)
        nums = {"hash": stamp, "tape": tag, "reach_start_row": s, "palm_row": palm, "glide_stops_ticks_before_palm": palm - stop,
                "distance_at_palm_px": round(abs(dx[palm] - hx[palm]), 1), "her_x_start": dx[s], "her_x_palm": dx[palm], "hero_x": hx[palm],
                "hero_hp_before": hp0, "hero_hp_after": hp1, "state_after_palm": rows[min(palm + ac + 2, n - 1)].get("Desire", {}).get("state"),
                "frames": [su, ac, rc]}
        (out / f"reach_numbers_{tag}_{stamp}.json").write_text(json.dumps(nums, indent=1))
        print(json.dumps(nums))
        # the 3x sheet: every 2nd tick from the start of the reach to 20 ticks after, cropped round both of them
        cells = list(range(s, min(e + 20, n), 2))
        cx = int((dx[palm] + hx[palm]) / 2)  # centred where the palm lands
        x0 = max(0, min(640 - 320, cx - 160))
        crop = (x0, 170, x0 + 320, 330)
        cols = 4
        rws = (len(cells) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * 970, rws * 500), (20, 16, 30))
        d = ImageDraw.Draw(sheet)
        for k, f in enumerate(cells):
            im = Image.open(pngs[f]).convert("RGB").crop(crop).resize((960, 480), Image.NEAREST)
            x, y = (k % cols) * 970 + 5, (k // cols) * 500 + 5
            sheet.paste(im, (x, y))
            t = f - s + 1
            phase = "wind-up" if t <= su else ("ACTIVE" if t <= su + ac else ("recovery" if t <= su + ac + rc else "after"))
            d.rectangle([x, y + 480, x + 300, y + 494], fill=(20, 16, 30))
            d.text((x + 4, y + 481), f"tick {t} {phase} {rows[f].get('Desire', {}).get('state')}  {stamp}", fill=(240, 240, 240))
        sheet.save(out / f"reach_sheet_{tag}_{stamp}.png")
        print("wrote", out / f"reach_sheet_{tag}_{stamp}.png")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
