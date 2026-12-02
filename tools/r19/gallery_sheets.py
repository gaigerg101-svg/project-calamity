#!/usr/bin/env python3
"""Run 19 lane A: capture the attack gallery of a phase and cut one 3x contact sheet per attack (12 fps: every 5th frame).

  python tools/r19/gallery_sheets.py 1 --out proofs/r19/lane_a/gallery_p1 [--max 2800]
Writes <out>/<move>_3x.png (frames from the move's start to its end + 20 ticks, cropped round the action, labelled with the tick) and
<out>/log.json. The frames are deleted afterwards (no video kept). The Godot run is capped at 290 s (the capture rule)."""
from __future__ import annotations

import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
os.environ.setdefault("CALAMITY_GODOT_SLOT", r"Local\CalamityGodotR20B")
from godot_slot import run_godot  # noqa: E402


def main() -> int:
    phase = int(sys.argv[1])
    out = ROOT / sys.argv[sys.argv.index("--out") + 1]
    mx = int(sys.argv[sys.argv.index("--max") + 1]) if "--max" in sys.argv else 2800
    out.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="r19a_gal_"))
    log = tmp / "log.json"
    r = run_godot(["--path", str(ROOT), "--fixed-fps", "60", "--write-movie", str(tmp / "f.png"), "res://tools/r19/gallery_capture.tscn", "--",
                   f"--phase={phase}", f"--max={mx}", f"--log={log}"], timeout_s=290)
    if not log.exists():
        print(r.stdout[-3000:])
        print("NO LOG (timed out: %s)" % r.timed_out)
        return 1
    rows = json.loads(log.read_text())
    shutil.copy(log, out / "log.json")
    frames = sorted(tmp.glob("f*.png"))
    # movie frame k (0-based) is physics tick k+1 roughly; map by index
    spans: dict[str, list[int]] = {}
    order: list[str] = []
    for i, row in enumerate(rows):
        mid = row[1]
        if mid == "":
            continue
        if mid not in spans:
            spans[mid] = [i, i]
            order.append(mid)
        elif i - spans[mid][1] < 30 and spans[mid][1] - spans[mid][0] < 600:
            spans[mid][1] = i
    for mid in order:
        a, b = spans[mid]
        b = min(b + 20, len(frames) - 1)
        idx = list(range(a, b + 1, 5))
        if not idx or idx[0] >= len(frames):
            continue
        cols = 4
        cw, ch = 640, 360
        sheet = Image.new("RGB", (cols * cw, ((len(idx) + cols - 1) // cols) * (ch + 14)), (16, 10, 20))
        for n, k in enumerate(idx):
            if k >= len(frames):
                break
            im = Image.open(frames[k]).convert("RGB")
            x = (n % cols) * cw
            y = (n // cols) * (ch + 14)
            sheet.paste(im, (x, y + 14))
            ImageDraw.Draw(sheet).text((x + 4, y + 1), f"{mid} t{rows[min(k, len(rows) - 1)][2]}", fill=(240, 230, 210))
        sheet.save(out / f"{mid}_sheet.png")
        # a full-frame 3x sheet of 6 key frames too (the whole screen: the patterns are wide)
        keys = idx[:: max(1, len(idx) // 6)][:6]
        full = Image.new("RGB", (3 * 640, 2 * 360), (0, 0, 0))
        for n, k in enumerate(keys):
            if k >= len(frames):
                break
            im = Image.open(frames[k]).convert("RGB")
            full.paste(im, ((n % 3) * 640, (n // 3) * 360))
        full.save(out / f"{mid}_full.png")
        print(f"{mid}: frames {a}-{b}, {len(idx)} cells")
    shutil.rmtree(tmp, ignore_errors=True)
    audit(rows, order, spans, out)
    return 0


def audit(rows: list, order: list, spans: dict, out: Path) -> None:
    """Run 20 B: the measurable part of the attack audit, per attack: position pops (> 20 px in one tick, not a blink), the longest
    drawing hold (ticks), slides (>= 24 px moved on one drawing), overlap ticks (>= 24 drawn px shared with him), the clips used."""
    if not rows or len(rows[0]) < 11:
        return
    res = {}
    for mid in order:
        a, b = spans[mid]
        rs = rows[a:b + 1]
        pops, hold, cur, slide, over, clips = [], 0, 1, 0, 0, []
        start = rs[0]
        for p, q in zip(rs, rs[1:]):
            step = ((q[5] - p[5]) ** 2 + (q[6] - p[6]) ** 2) ** 0.5
            if step > 20 and not q[9] and not p[9]:
                pops.append([q[2], round(step)])
            if q[7] == p[7] and q[8] == p[8]:
                cur += 1
                hold = max(hold, cur)
                moved = ((q[5] - start[5]) ** 2 + (q[6] - start[6]) ** 2) ** 0.5
                slide = max(slide, round(moved))
            else:
                cur = 1
                start = q
            if q[10] >= 24:
                over += 1
            if not clips or clips[-1] != q[8]:
                clips.append(q[8])
        res[mid] = {"pops": pops[:8], "longest_hold": hold, "slide_px_one_drawing": slide, "overlap_ticks": over, "clips": clips[:16]}
        print(f"AUDIT {mid}: pops {pops[:4]}, hold {hold}, slide {slide} px, overlap {over} ticks, clips {' > '.join(clips[:10])}")
    (out / "audit.json").write_text(json.dumps(res, indent=1))


if __name__ == "__main__":
    raise SystemExit(main())
